// Exclui uma conta do NewFitness e todos os dados dela, à mão — para o
// pedido de exclusão que chega pelo canal de apoio enquanto a Cloud
// Function `deleteMyAccount` não está publicada. Usa a MESMA lógica da
// Function (functions/lib/account.js), então apaga o mesmo:
//   * users/<uid> e TODAS as subcoleções;
//   * a ficha dele na lista de qualquer profissional (atual ou antigo);
//   * se for profissional: o vínculo dos alunos, os compromissos que ele
//     marcou e o código de convite;
//   * o pedido de profissional (professional_requests/<uid>, com CREF);
//   * a conversa de apoio (support_threads/<uid>);
//   * os arquivos em users/<uid>/ no Storage;
//   * o login (Firebase Auth).
//
// SEM cópia de segurança: os dados de saúde somem de verdade (LGPD).
// Recusa apagar a conta do admin.
//
// Uso (rode antes `npm run build` em functions):
//   node tool/excluir_conta.js <chave.json> <email-ou-uid> --conferir
//   node tool/excluir_conta.js <chave.json> <email-ou-uid> --gravar
'use strict';

const path = require('path');

const args = process.argv.slice(2);
const [keyPath, who] = args;
const gravar = args.includes('--gravar');
if (!keyPath || !who || (!gravar && !args.includes('--conferir'))) {
  console.error('Uso: <chave.json> <email-ou-uid> --conferir | --gravar');
  process.exit(1);
}

const ADMIN_EMAILS = ['isaquetrabalho005@gmail.com'];

const admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
const key = require(path.resolve(keyPath));
admin.initializeApp({
  credential: admin.credential.cert(key),
  storageBucket: `${key.project_id}.appspot.com`,
});
const { deleteAccountData } = require(path.join(__dirname, '..', 'functions', 'lib', 'account.js'));
const db = admin.firestore();
const auth = admin.auth();

(async () => {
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
  const profile = (await db.doc(`users/${uid}`).get()).data() || null;
  if (!user && !profile) throw new Error(`Conta "${who}" não encontrada. Nada foi feito.`);
  console.log(`Conta: ${profile?.name || '(sem perfil)'} · ${email || '(sem login)'} · uid ${uid} · papel ${profile?.role || '-'}`);

  if (!gravar) {
    const subs = await db.doc(`users/${uid}`).listCollections();
    console.log(`Subcoleções: ${subs.map((c) => c.id).join(', ') || '(nenhuma)'}`);
    console.log('Conferência apenas. Nada foi apagado. Para apagar, use --gravar.');
    return;
  }

  let bucket = null;
  try {
    bucket = admin.storage().bucket();
    await bucket.exists();
  } catch (_) {
    bucket = null; // Storage ainda não ativo no projeto.
  }
  const summary = await deleteAccountData(db, bucket, auth, uid);
  console.log('Apagado:', JSON.stringify(summary));
})().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
