// "Treino Semideus" completo (2-3 exercícios por grupo), pedido do usuário em 2026-12-22.
// Mattheus não treinou na semana; treino único de corpo inteiro. Cargas do histórico dele.
// Uso: node tool/biblioteca/semideus_completo.js <chave.json> --backup-dir <pasta> --gravar
'use strict';
const path = require('path');
const fs = require('fs');
const [keyPath] = process.argv.slice(2);
const backupDir = process.argv[process.argv.indexOf('--backup-dir') + 1];
const admin = require(path.join(__dirname, '..', '..', 'functions', 'node_modules', 'firebase-admin'));
admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(keyPath))) });
const db = admin.firestore();
const PLAN = 'users/ERP0apcdvyYJ3FqR5H6lQ1tUKMZ2/training_plans/bWeoyWsR1DSROluqBSIH';
const SOBRA = 'Deixe 1-2 reps sobrando; se fizer 10 limpas, suba 2,5 kg na próxima.';
const RESP = 'Não prenda a respiração; solte o ar no esforço.';
const it = (exerciseId, targetSets, targetReps, targetWeightsKg, restSeconds, notes = '') => ({
  exerciseId, targetSets, targetReps, targetWeightsKg, restSeconds, notes,
  replacedExerciseId: null, replacedExerciseName: null,
});
const ITEMS = [
  // Quadríceps
  it('squat', 3, '10', '27.5/27.5/30', 120, 'Aquecimento: 5-8 min de cardio leve + 1-2 séries leves. Pare em 9-10 reps. ' + RESP),
  it('leg_press', 2, '10', '50', 90, SOBRA),
  it('leg_extension', 2, '10', '50', 60),
  // Posterior
  it('romanian_deadlift', 3, '10', '20/20/22', 90, 'Coluna neutra, desce até o meio da canela. ' + RESP),
  it('leg_curl', 2, '10', '40', 60),
  // Peito
  it('dumbbell_bench_press', 3, '10', '18', 90, 'Carga por halter; se sobrar fôlego, tente 20.'),
  it('incline_dumbbell_press', 2, '10', '20', 90, 'Carga por halter.'),
  it('pec_deck', 2, '10', '50', 60),
  // Costas
  it('lat_pulldown', 3, '10', '50', 90, SOBRA),
  it('seated_cable_row', 3, '10', '40', 90, SOBRA),
  it('bent_over_row', 2, '10', '20', 90, 'Coluna neutra. ' + RESP),
  // Ombros
  it('dumbbell_shoulder_press', 3, '10', '18', 90, 'Carga por halter. Deixe 1-2 reps sobrando.'),
  it('lateral_raise', 2, '10', '6', 60, 'Carga por halter.'),
  it('machine_rear_delt_fly', 2, '10', '20', 60),
  // Bíceps
  it('cable_curl', 2, '10', '30', 60),
  it('hammer_curl', 2, '10', '12', 60, 'Carga por halter.'),
  // Tríceps
  it('triceps_bar_pushdown', 2, '10', '35', 60),
  it('tricep_extension', 2, '10', '30', 60),
  // Panturrilha
  it('seated_calf_raise', 2, '10', '55', 60),
  it('smith_calf_raise', 2, '10', '20', 60),
  // Abdômen
  it('plank', 2, '45 s', '', 45, 'Por tempo: segure a posição.'),
  it('leg_raise', 2, '12', '', 45),
];
(async () => {
  const ref = db.doc(PLAN);
  const plan = (await ref.get()).data();
  for (const e of ITEMS) {
    const snap = await db.doc(`exercises/${e.exerciseId}`).get();
    if (!snap.exists) throw new Error(`exercises/${e.exerciseId} não existe. Nada gravado.`);
    e.exerciseName = snap.get('name');
  }
  fs.mkdirSync(backupDir, { recursive: true });
  const file = path.join(backupDir, `semideus-backup-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(file, JSON.stringify(plan, null, 2));
  await ref.update({
    workouts: [{ label: 'Semideus – Corpo inteiro', exercises: ITEMS }],
    instructions: 'Corpo inteiro, 2-3 exercícios por grupo, 2-3 séries de 10 (cerca de 1h40). Sem falha total: 1-2 reps sobrando. Leve água e coma antes. Pare se sentir tontura, dor no peito ou falta de ar.',
  });
  const after = (await ref.get()).data();
  const sets = after.workouts[0].exercises.reduce((n, e) => n + e.targetSets, 0);
  console.log('Backup:', file);
  for (const e of after.workouts[0].exercises) console.log(e.exerciseName, '|', `${e.targetSets}x${e.targetReps}`, '|', e.targetWeightsKg || '-', '|', e.restSeconds + 's');
  console.log('Exercícios:', after.workouts[0].exercises.length, '| Séries:', sets);
  const daily = (await db.doc('users/ERP0apcdvyYJ3FqR5H6lQ1tUKMZ2/training_plans/2VqDpxM47sGrJ0yq80yX').get()).data();
  console.log('Plano diário intacto:', daily.workouts.map((w) => w.label).join(' / '));
})().catch((e) => { console.error(e.message); process.exit(1); });
