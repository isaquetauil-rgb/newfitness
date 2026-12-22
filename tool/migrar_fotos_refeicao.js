// Fotos de refeição antigas: troca a URL com token (`imageUrl`, que abre a
// foto para sempre, até para a nutricionista desvinculada) pelo caminho no
// Storage (`storagePath`, lido sob as regras) e INVALIDA o token do arquivo.
// Idempotente: foto já convertida é pulada.
//
// Uso (rode antes `npm run build` em functions):
//   node tool/migrar_fotos_refeicao.js <chave.json> --conferir
//   node tool/migrar_fotos_refeicao.js <chave.json> --gravar
//
// Depois de gravar, apps antigos (1.0.8 ou anterior) mostram essas fotos
// como "indisponível" até atualizar.
'use strict';

const path = require('path');

const args = process.argv.slice(2);
const [keyPath] = args;
const gravar = args.includes('--gravar');
if (!keyPath || (!gravar && !args.includes('--conferir'))) {
  console.error('Uso: <chave.json> --conferir | --gravar');
  process.exit(1);
}

const admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
const key = require(path.resolve(keyPath));
admin.initializeApp({
  credential: admin.credential.cert(key),
  storageBucket: `${key.project_id}.appspot.com`,
});
const { mealPhotoStoragePath } = require(path.join(__dirname, '..', 'functions', 'lib', 'ai_store.js'));
const db = admin.firestore();

(async () => {
  const snap = await db.collectionGroup('meal_photos').get();
  const todo = [];
  let done = 0;
  let invalid = 0;
  for (const doc of snap.docs) {
    const data = doc.data();
    if (typeof data.storagePath === 'string' && data.storagePath) {
      done++;
      continue;
    }
    const uid = doc.ref.parent.parent.id;
    const p = mealPhotoStoragePath(uid, data.imageUrl);
    if (!p) {
      invalid++;
      continue;
    }
    todo.push({ ref: doc.ref, path: p });
  }
  console.log(`Fotos: ${snap.size} · já convertidas: ${done} · a converter: ${todo.length} · sem link válido: ${invalid}`);
  if (!gravar) {
    console.log('Conferência apenas. Nada foi alterado. Para gravar, use --gravar.');
    return;
  }

  let bucket = null;
  try {
    bucket = admin.storage().bucket();
    await bucket.exists();
  } catch (_) {
    bucket = null;
  }
  for (const { ref, path: p } of todo) {
    await ref.update({ storagePath: p, imageUrl: admin.firestore.FieldValue.delete() });
    if (bucket) {
      // Tira o token: o link antigo para de abrir.
      await bucket
        .file(p)
        .setMetadata({ metadata: { firebaseStorageDownloadTokens: null } })
        .catch(() => undefined);
    }
  }
  console.log(`Convertidas: ${todo.length}${bucket ? ' (links antigos invalidados)' : ' (Storage inativo: tokens não mexidos)'}`);
})().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
