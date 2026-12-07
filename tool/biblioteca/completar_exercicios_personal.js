// Completa os exercícios do personal (users/<personal>/custom_exercises) com
// o que está vazio neles, copiando da versão geral equivalente
// (baseExerciseId): instruções, erros comuns, cuidados, tags, alternativas,
// padrão de movimento, dificuldade, séries/reps/descanso sugeridos e o
// vídeo conferido. Também padroniza o grupo antigo ("Pernas", "Ombro",
// "Trapézio") e a categoria antiga ("Cardio").
//
// Nunca troca o que já está preenchido (nome, vídeo próprio, observações do
// personal...). IDs não mudam; planos e treinos não são tocados.
//
// Uso:
//   node tool/biblioteca/completar_exercicios_personal.js <chave.json> --conferir
//   node tool/biblioteca/completar_exercicios_personal.js <chave.json> --backup-dir <pasta> --gravar
//
// Idempotente.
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

const OWNER = 'xRer1H54jPP5qUFatFzzeHiV0Va2';
const FILL = [
  'secondaryMuscles', 'category', 'movementPattern', 'difficultyLevel', 'isUnilateral',
  'tracksDuration', 'alternateName', 'description', 'instructions', 'commonMistakes',
  'careNotes', 'searchTags', 'alternativeExerciseIds', 'defaultSets', 'defaultReps',
  'defaultRestSeconds', 'defaultDurationSeconds', 'loadUnit', 'videoUrl',
];
// Nomes antigos → padronizados (o app já entende os antigos na leitura).
const GROUP = { pernas: null, ombro: 'Ombros', trapezio: 'Costas', braco: null };
const CATEGORY = { Cardio: 'cardio', funcional: 'forca', condicionamento: 'cardio', potencia: 'forca' };

const empty = (v) => v == null || v === '' || v === false || (Array.isArray(v) && v.length === 0);
const norm = (s) => (s || '').normalize('NFD').replace(/[̀-ͯ]/g, '').trim().toLowerCase();

const admin = require(path.join(__dirname, '..', '..', 'functions', 'node_modules', 'firebase-admin'));
admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(keyPath))) });
const db = admin.firestore();

(async () => {
  const col = db.collection(`users/${OWNER}/custom_exercises`);
  const docs = (await col.get()).docs;
  const updates = [];
  for (const d of docs) {
    const c = d.data();
    if (!c.baseExerciseId) { console.log(`${c.name}: sem versão geral, fica como está`); continue; }
    const base = (await db.doc(`exercises/${c.baseExerciseId}`).get()).data();
    if (!base) throw new Error(`${c.baseExerciseId} não existe. Nada gravado.`);
    const diff = {};
    for (const f of FILL) {
      if (empty(c[f]) && !empty(base[f])) diff[f] = base[f];
    }
    const g = norm(c.muscleGroup);
    if (g in GROUP) {
      const target = GROUP[g] ?? base.muscleGroup;
      if (target !== c.muscleGroup) diff.muscleGroup = target;
    }
    if (CATEGORY[c.category]) diff.category = CATEGORY[c.category];
    if (Object.keys(diff).length && c.professionalReviewPending !== true) {
      diff.professionalReviewPending = true;
    }
    if (!Object.keys(diff).length) { console.log(`${c.name}: já completo`); continue; }
    updates.push([d.ref, diff]);
    const shown = Object.keys(diff).filter((k) => k !== 'professionalReviewPending');
    console.log(`${c.name} (${d.id}) ← ${base.name}: ${shown.join(', ')}`
      + (diff.muscleGroup ? ` · grupo "${c.muscleGroup}" → "${diff.muscleGroup}"` : '')
      + (diff.category && c.category ? ` · categoria "${c.category}" → "${diff.category}"` : ''));
  }
  console.log(`Exercícios a completar: ${updates.length} de ${docs.length}`);
  if (!gravar) { console.log('[conferir] Nada foi gravado.'); process.exit(0); }
  if (!updates.length) { console.log('Nada a gravar.'); process.exit(0); }

  fs.mkdirSync(backupDir, { recursive: true });
  const file = path.join(backupDir, `custom-exercises-backup-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(file, JSON.stringify({ path: col.path, docs: Object.fromEntries(docs.map((d) => [d.id, d.data()])) }, null, 2));
  console.log(`Backup: ${file}`);
  const batch = db.batch();
  for (const [ref, diff] of updates) batch.set(ref, diff, { merge: true });
  await batch.commit();
  console.log('Gravado.');
  process.exit(0);
})().catch((e) => { console.error(e.message); process.exit(1); });
