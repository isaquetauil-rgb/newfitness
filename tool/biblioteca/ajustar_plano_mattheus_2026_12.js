// Ajustes de dezembro/2026 no plano "Treino Matheus" (pedido do personal):
//   * segunda, terça, quarta e sábado: descanso de 60 s e sem corrida/caminhada;
//   * terça: prancha e elevação de pernas (abdômen, flexores do quadril);
//   * sexta: rotação externa na polia no começo (manguito), crucifixo
//     inclinado com halteres, pullover na polia (serrátil) e prancha lateral
//     (oblíquos) no fim;
//   * sábado: elevação de ponta de pé (tibial).
// O resto do plano (séries, cargas, observações) não muda.
//
// Uso:
//   node tool/biblioteca/ajustar_plano_mattheus_2026_12.js <chave.json> --conferir
//   node tool/biblioteca/ajustar_plano_mattheus_2026_12.js <chave.json> --backup-dir <pasta> --gravar
//
// Idempotente: rodar de novo não muda nada.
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
const CARDIO = 'pt_corrida_caminhada';
const REST_60 = ['Segunda', 'Terça', 'Quarta', 'Sábado'];

const item = (exerciseId, targetSets, targetReps, restSeconds, notes) => ({
  exerciseId, targetSets, targetReps, targetWeightsKg: '', restSeconds, notes,
  replacedExerciseId: null, replacedExerciseName: null,
});

// Dia (começo do rótulo) → exercícios a pôr no começo e no fim.
const ADD = {
  'Terça': {
    end: [
      item('plank', 3, '30-45 s', 60, 'Abdômen. Por tempo: segure a posição.'),
      item('leg_raise', 3, '12', 60, 'Abdômen inferior e flexores do quadril.'),
    ],
  },
  'Sexta': {
    start: [item('cable_external_rotation', 2, '15', 45, 'Aquecimento do manguito rotador, carga leve.')],
    end: [
      item('incline_dumbbell_fly', 3, '12', 60, 'Carga livre.'),
      item('cable_pullover', 3, '12-15', 60, 'Serrátil e dorsal. Braços quase estendidos.'),
      item('side_plank', 3, '30 s cada lado', 45, 'Oblíquos.'),
    ],
  },
  'Sábado': {
    end: [item('tibialis_raise', 2, '15-20', 60, 'Tibial (frente da canela). Costas na parede.')],
  },
};

const admin = require(path.join(__dirname, '..', '..', 'functions', 'node_modules', 'firebase-admin'));
admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(keyPath))) });
const db = admin.firestore();

const dayKey = (label) => [...REST_60, 'Sexta'].find((d) => label.startsWith(d));

(async () => {
  const ref = db.doc(PLAN);
  const plan = (await ref.get()).data();

  // Nomes exatos da biblioteca (e confere que todos existem).
  const names = {};
  for (const day of Object.values(ADD)) {
    for (const e of [...(day.start || []), ...(day.end || [])]) {
      const snap = await db.doc(`exercises/${e.exerciseId}`).get();
      if (!snap.exists) throw new Error(`exercises/${e.exerciseId} não existe. Nada gravado.`);
      names[e.exerciseId] = snap.get('name');
    }
  }

  const changes = [];
  const workouts = plan.workouts.map((w) => {
    const key = dayKey(w.label);
    let ex = w.exercises.map((e) => ({ ...e }));
    if (REST_60.includes(key)) {
      const before = ex.length;
      ex = ex.filter((e) => e.exerciseId !== CARDIO);
      if (ex.length !== before) changes.push(`${w.label}: tira Corrida/caminhada`);
      for (const e of ex) {
        if (e.restSeconds !== 60) {
          changes.push(`${w.label}: ${e.exerciseName} descanso ${e.restSeconds}s → 60s`);
          e.restSeconds = 60;
        }
      }
    }
    const add = ADD[key];
    if (add) {
      const has = (id) => ex.some((e) => e.exerciseId === id);
      const start = (add.start || []).filter((e) => !has(e.exerciseId))
        .map((e) => ({ ...e, exerciseName: names[e.exerciseId] }));
      const end = (add.end || []).filter((e) => !has(e.exerciseId))
        .map((e) => ({ ...e, exerciseName: names[e.exerciseId] }));
      for (const e of [...start, ...end]) {
        changes.push(`${w.label}: + ${e.exerciseName} ${e.targetSets}x${e.targetReps}, ${e.restSeconds}s`);
      }
      ex = [...start, ...ex, ...end];
    }
    return { ...w, exercises: ex };
  });

  changes.forEach((c) => console.log(c));
  console.log(`Mudanças: ${changes.length} · exercícios por dia: ${JSON.stringify(workouts.map((w) => w.exercises.length))}`);
  if (!changes.length) { console.log('Nada a gravar.'); process.exit(0); }
  if (!gravar) { console.log('[conferir] Nada foi gravado.'); process.exit(0); }

  fs.mkdirSync(backupDir, { recursive: true });
  const file = path.join(backupDir, `plano-mattheus-backup-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(file, JSON.stringify({ path: PLAN, workouts: plan.workouts }, null, 2));
  console.log(`Backup do plano: ${file}`);
  await ref.update({ workouts });
  console.log('Gravado.');
  process.exit(0);
})().catch((e) => { console.error(e.message); process.exit(1); });
