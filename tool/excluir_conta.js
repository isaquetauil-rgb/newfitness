// Exclui uma conta do NewFitness e todos os dados dela (pedido de exclusão
// feito pelo app em Perfil > Privacidade > Excluir minha conta).
//
// Uso:
//   node tool/excluir_conta.js <chave.json> <email-ou-uid> --conferir
//   node tool/excluir_conta.js <chave.json> <email-ou-uid> --backup-dir <pasta> --gravar
//
// O que apaga:
//   * users/<uid> e TODAS as subcoleções (treinos, planos, fotos registradas,
//     refeições, avaliações, conversas, recordes, mensalidade...);
//   * a conversa do canal de apoio (support_threads/<uid>);
//   * a ficha dele na lista do personal e da nutricionista;
//   * as fotos no Storage (se o Storage estiver ativo);
//   * o login (Firebase Auth).
// Se a conta for de personal/nutricionista, os alunos vinculados ficam sem
// vínculo (o campo é removido), não apontando para uma conta apagada.
//
// Antes de gravar, salva uma cópia de tudo em <pasta>. Recusa apagar a conta
// do admin.
'use strict';

const path = require('path');
const fs = require('fs');

const args = process.argv.slice(2);
const [keyPath, who] = args;
const gravar = args.includes('--gravar');
const backupDir = args.includes('--backup-dir') ? args[args.indexOf('--backup-dir') + 1] : null;
if (!keyPath || !who || (!gravar && !args.includes('--conferir')) || (gravar && !backupDir)) {
  console.error('Uso: <chave.json> <email-ou-uid> --conferir | --backup-dir <pasta> --gravar');
  process.exit(1);
}

const ADMIN_EMAILS = ['isaquetrabalho005@gmail.com'];

const admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(keyPath))) });
const db = admin.firestore();
const auth = admin.auth();

const plain = (v) => {
  if (v instanceof admin.firestore.Timestamp) return { __timestamp: v.toMillis() };
  if (Array.isArray(v)) return v.map(plain);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, plain(x)]));
  return v;
};

/** Copia um documento e todas as subcoleções (para o backup). */
async function dump(ref) {
  const snap = await ref.get();
  const out = { path: ref.path, data: snap.exists ? plain(snap.data()) : null, sub: {} };
  for (const col of await ref.listCollections()) {
    const docs = await col.listDocuments();
    out.sub[col.id] = [];
    for (const d of docs) out.sub[col.id].push(await dump(d));
  }
  return out;
}

const count = (node) => (node.data ? 1 : 0)
  + Object.values(node.sub).reduce((n, docs) => n + docs.reduce((m, d) => m + count(d), 0), 0);

(async () => {
  // 1. Quem é.
  let user;
  try {
    user = who.includes('@') ? await auth.getUserByEmail(who) : await auth.getUser(who);
  } catch (_) {
    user = null;
  }
  const uid = user ? user.uid : who;
  const email = user ? user.email : null;
  if (email && ADMIN_EMAILS.includes(email.toLowerCase())) {
    throw new Error('Esta é a conta do admin: não apago. Nada foi feito.');
  }
  const userRef = db.doc(`users/${uid}`);
  const profile = (await userRef.get()).data() || null;
  if (!user && !profile) throw new Error(`Conta "${who}" não encontrada. Nada foi feito.`);
  console.log(`Conta: ${profile?.name || '(sem perfil)'} · ${email || '(sem login)'} · uid ${uid} · papel ${profile?.role || '-'}`);

  // 2. O que existe.
  const userDump = await dump(userRef);
  const supportDump = await dump(db.doc(`support_threads/${uid}`));
  const entries = [];
  if (profile?.instructorId) entries.push(db.doc(`users/${profile.instructorId}/students/${uid}`));
  if (profile?.nutritionistId) entries.push(db.doc(`users/${profile.nutritionistId}/nutrition_students/${uid}`));
  const entryDumps = [];
  for (const ref of entries) {
    const s = await ref.get();
    if (s.exists) entryDumps.push({ path: ref.path, data: plain(s.data()) });
  }
  const linked = [];
  for (const field of ['instructorId', 'nutritionistId']) {
    const q = await db.collection('users').where(field, '==', uid).get();
    for (const d of q.docs) linked.push({ ref: d.ref, field, name: d.get('name') });
  }
  let files = [];
  try {
    [files] = await admin.storage().bucket().getFiles({ prefix: `users/${uid}/` });
  } catch (_) {
    files = null; // Storage ainda não ativo no projeto.
  }

  console.log(`Documentos do usuário (com subcoleções): ${count(userDump)}`);
  for (const [col, docs] of Object.entries(userDump.sub)) console.log(`  ${col}: ${docs.length}`);
  console.log(`Conversa de apoio: ${count(supportDump)} documento(s)`);
  console.log(`Ficha na lista do personal/nutricionista: ${entryDumps.length}`);
  console.log(`Alunos que perdem o vínculo com esta conta: ${linked.length}${linked.length ? ` (${linked.map((l) => l.name).join(', ')})` : ''}`);
  console.log(`Arquivos no Storage: ${files === null ? 'Storage não ativo' : files.length}`);
  console.log(`Login: ${user ? 'existe, será apagado' : 'não existe'}`);
  if (!gravar) { console.log('[conferir] Nada foi apagado.'); process.exit(0); }

  // 3. Backup completo antes de apagar.
  fs.mkdirSync(backupDir, { recursive: true });
  const file = path.join(backupDir, `conta-excluida-${uid}-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(file, JSON.stringify({
    uid, email, apagadoEm: new Date().toISOString(),
    user: userDump, support: supportDump, entries: entryDumps,
    linked: linked.map((l) => ({ path: l.ref.path, field: l.field })),
    storage: files === null ? null : files.map((f) => f.name),
  }, null, 2));
  console.log(`Backup: ${file}`);

  // 4. Apaga.
  for (const l of linked) await l.ref.update({ [l.field]: admin.firestore.FieldValue.delete() });
  for (const ref of entries) await ref.delete();
  await db.recursiveDelete(db.doc(`support_threads/${uid}`));
  await db.recursiveDelete(userRef);
  if (files && files.length) await Promise.all(files.map((f) => f.delete()));
  if (user) await auth.deleteUser(uid);
  console.log('Conta excluída.');
  process.exit(0);
})().catch((e) => { console.error(e.message); process.exit(1); });
