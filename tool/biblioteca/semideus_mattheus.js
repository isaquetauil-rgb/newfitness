// Acrescenta o treino "Semideus – Corpo inteiro" ao plano do Mattheus
// (pedido do personal em 2026-12-22). Os outros treinos não mudam.
// Uso: node tool/biblioteca/semideus_mattheus.js <chave.json> --conferir
//      node tool/biblioteca/semideus_mattheus.js <chave.json> --backup-dir <pasta> --gravar
// Idempotente: se o treino já existe, não faz nada.
'use strict';
const path = require('path');
const fs = require('fs');
const args = process.argv.slice(2);
const keyPath = args[0];
const gravar = args.includes('--gravar');
const backupDir = args.includes('--backup-dir') ? args[args.indexOf('--backup-dir') + 1] : null;
if (!keyPath || (!gravar && !args.includes('--conferir')) || (gravar && !backupDir)) {
  console.error('Uso: <chave.json> --conferir | --backup-dir <pasta> --gravar');
  process.exit(1);
}
const PLAN = 'users/ERP0apcdvyYJ3FqR5H6lQ1tUKMZ2/training_plans/2VqDpxM47sGrJ0yq80yX';
const LABEL = 'Semideus – Corpo inteiro';
const it = (exerciseId, targetSets, targetReps, targetWeightsKg, restSeconds, notes) => ({
  exerciseId, targetSets, targetReps, targetWeightsKg, restSeconds, notes,
  replacedExerciseId: null, replacedExerciseName: null,
});
const PESADO = 'Última série perto da falha (sobram 1-2 reps).';
const ITEMS = [
  it('squat', 3, '10', '27.5', 90, 'Faça 1 série leve antes. ' + PESADO),
  it('dumbbell_bench_press', 3, '10', '18', 90, 'Carga por halter; se sobrar fôlego, tente 20. ' + PESADO),
  it('lat_pulldown', 3, '10', '50', 90, PESADO),
  it('romanian_deadlift', 3, '10', '22', 90, 'Costas retas, desce até o meio da canela.'),
  it('dumbbell_shoulder_press', 3, '10', '18', 90, 'Carga por halter. ' + PESADO),
  it('seated_cable_row', 3, '10', '40', 90, 'Se fácil, tente 45. ' + PESADO),
  it('cable_curl', 2, '10', '30', 60, ''),
  it('triceps_bar_pushdown', 2, '10', '35', 60, ''),
  it('seated_calf_raise', 2, '10', '55', 60, ''),
  it('plank', 2, '45 s', '', 45, 'Por tempo: segure a posição.'),
];
const admin = require(path.join(__dirname, '..', '..', 'functions', 'node_modules', 'firebase-admin'));
admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(keyPath))) });
const db = admin.firestore();
(async () => {
  // 1) O plano do dia a dia volta a ser exatamente o de antes (sem o Semideus).
  const dailyRef = db.doc(PLAN);
  const daily = (await dailyRef.get()).data();
  const kept = daily.workouts.filter((w) => w.label !== LABEL);
  // 2) Plano separado "Treino Semideus".
  const col = db.collection('users/ERP0apcdvyYJ3FqR5H6lQ1tUKMZ2/training_plans');
  const existing = (await col.where('title', '==', 'Treino Semideus').get()).docs;
  for (const e of ITEMS) {
    const snap = await db.doc(`exercises/${e.exerciseId}`).get();
    if (!snap.exists) throw new Error(`exercises/${e.exerciseId} não existe. Nada gravado.`);
    e.exerciseName = snap.get('name');
  }
  console.log('Plano diário hoje:', daily.workouts.map((w) => w.label).join(' / '));
  console.log('Plano diário depois:', kept.map((w) => w.label).join(' / '));
  console.log('Plano Semideus já existe:', existing.length > 0);
  if (!gravar) { console.log('CONFERIR: nada gravado.'); return; }
  if (kept.length !== daily.workouts.length) await dailyRef.update({ workouts: kept });
  if (existing.length === 0) {
    await col.add({
      studentUid: daily.studentUid,
      instructorUid: daily.instructorUid,
      title: 'Treino Semideus',
      instructions: 'Corpo inteiro, pesado. 2-3 séries de 10; última série perto da falha.',
      createdAt: Date.now(),
      workouts: [{ label: LABEL, exercises: ITEMS }],
    });
  }
  const backup = JSON.parse(fs.readFileSync('C:/dev/backups/plano-mattheus-backup-2026-12-22T17-33-46-789Z.json', 'utf8'));
  const now = (await dailyRef.get()).data();
  console.log('Plano diário idêntico ao backup:', JSON.stringify(now.workouts) === JSON.stringify(backup.workouts));
  const plans = await col.get();
  for (const d of plans.docs) console.log('PLANO', d.id, '|', d.get('title'), '|', d.get('workouts').map((w) => w.label).join(' / '));
})().catch((e) => { console.error(e.message); process.exit(1); });
