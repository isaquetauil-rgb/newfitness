// Comentário do personal no treino do aluno (`users/{uid}/workouts/{id}`):
// só o personal vinculado mexe, e só no campo `coachComment`. Contra o
// Firestore Emulator. Dados fictícios.
'use strict';

const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc, deleteField } = require('firebase/firestore');

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-newfitness-rules-test',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/aluno'), { role: 'student', instructorId: 'personal' });
    await setDoc(doc(db, 'users/personal'), { role: 'instructor' });
    await setDoc(doc(db, 'users/outro'), { role: 'instructor' });
    await setDoc(doc(db, 'users/aluno/workouts/w1'), { userId: 'aluno', name: 'Treino A' });
  });
});

const as = (uid) => testEnv.authenticatedContext(uid).firestore();
const good = { text: 'Mandou bem!', authorName: 'Personal', at: 1765000000000 };
const w1 = (uid) => doc(as(uid), 'users/aluno/workouts/w1');

test('personal vinculado comenta, edita e apaga', async () => {
  await assertSucceeds(updateDoc(w1('personal'), { coachComment: good }));
  await assertSucceeds(updateDoc(w1('personal'), { coachComment: { ...good, text: 'Outro' } }));
  await assertSucceeds(updateDoc(w1('personal'), { coachComment: deleteField() }));
});

test('outro personal não comenta', async () => {
  await assertFails(updateDoc(w1('outro'), { coachComment: good }));
});

test('personal não mexe em outro campo do treino', async () => {
  await assertFails(updateDoc(w1('personal'), { name: 'Hackeado' }));
  await assertFails(updateDoc(w1('personal'), { coachComment: good, name: 'X' }));
});

test('comentário com formato errado é recusado', async () => {
  await assertFails(updateDoc(w1('personal'), { coachComment: { ...good, text: '' } }));
  await assertFails(updateDoc(w1('personal'), { coachComment: { ...good, text: 'a'.repeat(501) } }));
  await assertFails(updateDoc(w1('personal'), { coachComment: { ...good, extra: 1 } }));
  await assertFails(updateDoc(w1('personal'), { coachComment: 'oi' }));
});

test('personal não cria treino para o aluno', async () => {
  await assertFails(setDoc(doc(as('personal'), 'users/aluno/workouts/w2'), { coachComment: good }));
});

test('o próprio aluno continua gravando o treino com o comentário', async () => {
  // O personal comenta; o aluno regrava o treino com o mesmo comentário.
  await assertSucceeds(updateDoc(w1('personal'), { coachComment: good }));
  await assertSucceeds(setDoc(w1('aluno'), { userId: 'aluno', name: 'Treino A', coachComment: good }));
});

test('aluno não forja nem altera o comentário do personal', async () => {
  const aluno = testEnv.authenticatedContext('aluno').firestore();
  const good = { text: 'Mandou bem', authorName: 'Personal', at: 1 };
  // Criar já com comentário: bloqueado.
  await assertFails(setDoc(doc(aluno, 'users/aluno/workouts/w2'), { userId: 'aluno', coachComment: good }));
  // Pôr comentário num treino seu: bloqueado.
  await assertFails(updateDoc(doc(aluno, 'users/aluno/workouts/w1'), { coachComment: good }));
  // O resto do treino continua livre.
  await assertSucceeds(setDoc(doc(aluno, 'users/aluno/workouts/w3'), { userId: 'aluno', name: 'Treino B' }));
  await assertSucceeds(updateDoc(doc(aluno, 'users/aluno/workouts/w1'), { name: 'Treino A2' }));
  // Com comentário do personal: alterar o texto é bloqueado; regravar o
  // treino igual ou sem o comentário é permitido.
  const personal = testEnv.authenticatedContext('personal').firestore();
  await assertSucceeds(updateDoc(doc(personal, 'users/aluno/workouts/w1'), { coachComment: good }));
  await assertFails(updateDoc(doc(aluno, 'users/aluno/workouts/w1'), { coachComment: { ...good, text: 'Aprovado!' } }));
  await assertSucceeds(updateDoc(doc(aluno, 'users/aluno/workouts/w1'), { name: 'Treino A3' }));
  await assertSucceeds(setDoc(doc(aluno, 'users/aluno/workouts/w1'), { userId: 'aluno', name: 'Treino A', coachComment: good }));
  await assertSucceeds(setDoc(doc(aluno, 'users/aluno/workouts/w1'), { userId: 'aluno', name: 'Treino A' }));
});
