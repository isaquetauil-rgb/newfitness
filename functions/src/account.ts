import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { isAdminToken } from "./admin";

/** Palavra que o usuário digita no app para confirmar. */
export const DELETE_CONFIRMATION = "EXCLUIR";

/** O login precisa ter sido refeito há no máximo 10 minutos. */
export const RECENT_LOGIN_SECONDS = 10 * 60;

type Firestore = admin.firestore.Firestore;
type Bucket = ReturnType<admin.storage.Storage["bucket"]>;
type Auth = admin.auth.Auth;

export interface DeletionSummary {
  linkedStudents: number;
  listEntries: number;
  appointments: number;
  inviteCodes: number;
  storageFiles: number;
}

/**
 * Apaga TUDO de [uid] (LGPD, direito de eliminação). Sem cópia de
 * segurança: o dado some de verdade. Idempotente — rodar de novo não falha.
 *
 * - `users/{uid}` e todas as subcoleções (treinos, PAR-Q, avaliações,
 *   fotos registradas, refeições, conversas, financeiro...);
 * - a ficha dele na lista de QUALQUER profissional (atual ou anterior):
 *   `users/{prof}/students/{uid}` e `nutrition_students/{uid}`;
 * - se for profissional: tira o vínculo dos alunos, apaga os compromissos
 *   que ele marcou na agenda deles e o código de convite;
 * - o pedido de profissional (`professional_requests/{uid}`, com CREF);
 * - a conversa de apoio (`support_threads/{uid}`);
 * - os arquivos em `users/{uid}/` no Storage;
 * - o login (Firebase Auth).
 */
export async function deleteAccountData(
  db: Firestore,
  bucket: Bucket | null,
  auth: Auth,
  uid: string
): Promise<DeletionSummary> {
  const summary: DeletionSummary = {
    linkedStudents: 0,
    listEntries: 0,
    appointments: 0,
    inviteCodes: 0,
    storageFiles: 0,
  };
  const FieldValue = admin.firestore.FieldValue;

  // 1. Alunos que apontam para ele (se for personal/nutricionista).
  for (const field of ["instructorId", "nutritionistId"]) {
    const linked = await db.collection("users").where(field, "==", uid).get();
    for (const doc of linked.docs) {
      await doc.ref.update({ [field]: FieldValue.delete() });
      summary.linkedStudents++;
    }
  }

  // 2. Compromissos que ele marcou na agenda dos alunos.
  const appts = await db
    .collectionGroup("appointments")
    .where("instructorUid", "==", uid)
    .orderBy("start")
    .get();
  for (const doc of appts.docs) {
    await doc.ref.delete();
    summary.appointments++;
  }

  // 3. A ficha dele nas listas de todos os profissionais (atuais e antigos).
  const professionals = await db
    .collection("users")
    .where("role", "in", ["instructor", "nutritionist"])
    .get();
  for (const prof of professionals.docs) {
    if (prof.id === uid) continue;
    for (const list of ["students", "nutrition_students"]) {
      const entry = prof.ref.collection(list).doc(uid);
      if ((await entry.get()).exists) {
        await entry.delete();
        summary.listEntries++;
      }
    }
  }

  // 4. Código de convite reservado.
  const codes = await db.collection("invite_codes").where("uid", "==", uid).get();
  for (const doc of codes.docs) {
    await doc.ref.delete();
    summary.inviteCodes++;
  }

  // 5. Pedido de profissional, conversa de apoio e o próprio usuário.
  await db.recursiveDelete(db.doc(`professional_requests/${uid}`));
  await db.recursiveDelete(db.doc(`support_threads/${uid}`));
  await db.recursiveDelete(db.doc(`users/${uid}`));

  // 6. Arquivos (fotos do corpo, refeições, vídeos, exportações).
  if (bucket) {
    const [files] = await bucket.getFiles({ prefix: `users/${uid}/` });
    await Promise.all(files.map((f) => f.delete().catch(() => undefined)));
    summary.storageFiles = files.length;
  }

  // 7. O login.
  await auth.deleteUser(uid).catch((err: { code?: string }) => {
    if (err?.code !== "auth/user-not-found") throw err;
  });
  return summary;
}

/**
 * "Excluir minha conta" no app (Perfil > Privacidade). Exige: login,
 * confirmação digitada e login refeito há pouco (senha digitada de novo),
 * para que um celular desbloqueado não apague a conta de ninguém. A conta
 * do admin não pode ser apagada por aqui.
 */
export const deleteMyAccount = onCall(
  { timeoutSeconds: 300, memory: "512MiB" },
  async (request) => {
    const auth = request.auth;
    if (!auth) throw new HttpsError("unauthenticated", "Entre na sua conta.");
    if (isAdminToken(auth.token)) {
      throw new HttpsError(
        "permission-denied",
        "A conta do administrador não pode ser excluída pelo app."
      );
    }
    const data = (request.data ?? {}) as { confirm?: unknown };
    if (data.confirm !== DELETE_CONFIRMATION) {
      throw new HttpsError(
        "invalid-argument",
        `Digite ${DELETE_CONFIRMATION} para confirmar.`
      );
    }
    const authTime = Number(auth.token.auth_time ?? 0);
    const now = Math.floor(Date.now() / 1000);
    if (!authTime || now - authTime > RECENT_LOGIN_SECONDS) {
      throw new HttpsError(
        "failed-precondition",
        "Por segurança, digite sua senha de novo antes de excluir a conta."
      );
    }
    let bucket: Bucket | null = null;
    try {
      bucket = admin.storage().bucket();
    } catch {
      bucket = null;
    }
    const summary = await deleteAccountData(
      admin.firestore(),
      bucket,
      admin.auth(),
      auth.uid
    );
    console.log("deleteMyAccount", auth.uid, JSON.stringify(summary));
    return { ok: true };
  }
);
