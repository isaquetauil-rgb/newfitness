'use strict';

// "Excluir minha conta" (Cloud Function deleteMyAccount): apaga tudo do
// usuário, inclusive a ficha em profissionais antigos, o pedido de
// profissional e os arquivos. Roda contra os emuladores (auth, firestore,
// storage) — precisa de `npm run build` em functions antes.

const { test, before, describe } = require('node:test');
const assert = require('node:assert/strict');

const PROJECT_ID = 'demo-newfitness-rules-test';
const BUCKET = `${PROJECT_ID}.appspot.com`;
process.env.GCLOUD_PROJECT = PROJECT_ID;
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_STORAGE_EMULATOR_HOST = '127.0.0.1:9199';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';

const admin = require('../functions/node_modules/firebase-admin');
admin.initializeApp({ projectId: PROJECT_ID, storageBucket: BUCKET });
const db = admin.firestore();
const bucket = admin.storage().bucket();

const {
  deleteMyAccount,
  deleteAccountData,
  DELETE_CONFIRMATION,
} = require('../functions/lib/account.js');

const now = () => Math.floor(Date.now() / 1000);
const call = (uid, data, token = {}) =>
  deleteMyAccount.run({
    data,
    auth: uid ? { uid, token: { email: `${uid}@x.test`, auth_time: now(), ...token } } : undefined,
  });

async function exists(path) {
  return (await db.doc(path).get()).exists;
}

async function seed(suffix) {
  const aluno = `aluno-${suffix}`;
  const personal = `personal-${suffix}`;
  const antigo = `antigo-${suffix}`;
  await admin.auth().createUser({ uid: aluno, email: `${aluno}@x.test`, password: 'senha-123' });
  await db.doc(`users/${aluno}`).set({ role: 'student', instructorId: personal, name: 'Aluno' });
  await db.doc(`users/${aluno}/workouts/w1`).set({ name: 'Treino A' });
  await db.doc(`users/${aluno}/health_screenings/s1`).set({ answers: [true] });
  await db.doc(`users/${aluno}/appointments/a1`).set({ instructorUid: personal, start: 1 });
  await db.doc(`users/${personal}`).set({ role: 'instructor', name: 'Personal' });
  await db.doc(`users/${personal}/students/${aluno}`).set({ name: 'Aluno', active: true });
  await db.doc(`users/${antigo}`).set({ role: 'nutritionist', name: 'Nutri antiga' });
  await db.doc(`users/${antigo}/nutrition_students/${aluno}`).set({ name: 'Aluno', email: 'a@x', active: false });
  await db.doc(`professional_requests/${aluno}`).set({ cref: '123', status: 'rejected' });
  await db.doc(`professional_requests/${aluno}/history/h1`).set({ at: 1 });
  await db.doc(`support_threads/${aluno}`).set({ studentName: 'Aluno' });
  await db.doc(`support_threads/${aluno}/messages/m1`).set({ text: 'oi' });
  await bucket.file(`users/${aluno}/meal_photos/f1.jpg`).save(Buffer.from('x'));
  await bucket.file(`users/${aluno}/body_photos/f2.jpg`).save(Buffer.from('y'));
  return { aluno, personal, antigo };
}

describe('deleteMyAccount', () => {
  before(async () => {
    // Garante que os emuladores respondem.
    await db.doc('ping/x').set({ ok: true });
  });

  test('apaga dados, fichas em profissionais antigos, pedido, apoio, arquivos e login', async () => {
    const { aluno, personal, antigo } = await seed(`a${Date.now()}`);
    const res = await call(aluno, { confirm: DELETE_CONFIRMATION });
    assert.deepEqual(res, { ok: true });

    assert.equal(await exists(`users/${aluno}`), false);
    assert.equal(await exists(`users/${aluno}/workouts/w1`), false);
    assert.equal(await exists(`users/${aluno}/health_screenings/s1`), false);
    assert.equal(await exists(`users/${personal}/students/${aluno}`), false);
    assert.equal(await exists(`users/${antigo}/nutrition_students/${aluno}`), false);
    assert.equal(await exists(`professional_requests/${aluno}`), false);
    assert.equal(await exists(`professional_requests/${aluno}/history/h1`), false);
    assert.equal(await exists(`support_threads/${aluno}/messages/m1`), false);
    const [files] = await bucket.getFiles({ prefix: `users/${aluno}/` });
    assert.equal(files.length, 0);
    await assert.rejects(admin.auth().getUser(aluno), /no user record|user-not-found/i);
    // O personal continua existindo.
    assert.equal(await exists(`users/${personal}`), true);
  });

  test('personal excluído: alunos perdem o vínculo e a agenda dele some', async () => {
    const { aluno, personal } = await seed(`b${Date.now()}`);
    await admin.auth().createUser({ uid: personal, email: `${personal}@x.test` });
    await call(personal, { confirm: DELETE_CONFIRMATION });
    const student = (await db.doc(`users/${aluno}`).get()).data();
    assert.equal(student.instructorId, undefined);
    assert.equal(await exists(`users/${aluno}/appointments/a1`), false);
    assert.equal(await exists(`users/${aluno}/workouts/w1`), true);
  });

  test('recusa sem confirmação, sem login recente, sem login e admin', async () => {
    await assert.rejects(call('x', {}), /EXCLUIR/);
    await assert.rejects(
      call('x', { confirm: DELETE_CONFIRMATION }, { auth_time: now() - 3600 }),
      /senha de novo/,
    );
    await assert.rejects(call(null, { confirm: DELETE_CONFIRMATION }), /Entre na sua conta/);
    await assert.rejects(
      call('dono', { confirm: DELETE_CONFIRMATION }, {
        email: 'isaquetrabalho005@gmail.com',
        email_verified: true,
      }),
      /administrador/,
    );
  });

  test('rodar de novo não falha (idempotente)', async () => {
    const { aluno } = await seed(`c${Date.now()}`);
    await deleteAccountData(db, bucket, admin.auth(), aluno);
    await deleteAccountData(db, bucket, admin.auth(), aluno);
    assert.equal(await exists(`users/${aluno}`), false);
  });
});
