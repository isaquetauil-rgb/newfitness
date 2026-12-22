// Ajustes do Marcos (personal) no "Treino Semideus" do Mattheus, 2026-12-22.
// Uso: node tool/biblioteca/semideus_ajustes_marcos.js <chave.json> --backup-dir <pasta> --gravar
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
const CHANGES = {
  squat: { targetWeightsKg: '27.5/27.5/30', restSeconds: 120, notes: 'Aquecimento: 5-8 min de cardio leve + 1-2 séries leves. Pare em 9-10 reps. Não prenda a respiração; solte o ar ao subir.' },
  lat_pulldown: { notes: SOBRA },
  seated_cable_row: { notes: SOBRA },
  romanian_deadlift: { targetWeightsKg: '20/20/22', notes: 'Coluna neutra, desce até o meio da canela. Não prenda a respiração.' },
};
(async () => {
  const ref = db.doc(PLAN);
  const plan = (await ref.get()).data();
  fs.mkdirSync(backupDir, { recursive: true });
  const file = path.join(backupDir, `semideus-backup-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(file, JSON.stringify(plan, null, 2));
  const w = plan.workouts[0];
  w.exercises = w.exercises.map((e) => (CHANGES[e.exerciseId] ? { ...e, ...CHANGES[e.exerciseId] } : e));
  await ref.update({
    workouts: [w],
    instructions: 'Corpo inteiro, pesado, 2-3 séries de 10. Sem falha total: 1-2 reps sobrando. Pare se sentir tontura, dor no peito ou falta de ar. Melhor dia: quinta.',
  });
  const after = (await ref.get()).data();
  console.log('Backup:', file);
  for (const e of after.workouts[0].exercises) console.log(e.exerciseName, '|', `${e.targetSets}x${e.targetReps}`, '|', e.targetWeightsKg || '-', '|', e.restSeconds + 's', '|', e.notes);
})().catch((e) => { console.error(e.message); process.exit(1); });
