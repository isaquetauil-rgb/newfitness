// Cria contas e dados FICTÍCIOS no Firebase Emulator local, para testar o app
// sem o projeto real. Recusa rodar sem os emuladores. Ver README.md.
//
// Contas (senha abaixo): admin, personal, nutricionista e dois alunos. A
// "Aluno Teste" está vinculada ao personal e à nutricionista, tem plano,
// treinos nesta semana e na passada, compromisso hoje, plano alimentar e uma
// refeição registrada; o "Bia Teste" só tem personal (sem plano nem treino),
// para os painéis mostrarem quem precisa de atenção.
'use strict';

process.env.GCLOUD_PROJECT = 'newfitnessappbr';
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';

const admin = require('../functions/node_modules/firebase-admin');
admin.initializeApp({ projectId: 'newfitnessappbr' });

const PASSWORD = 'teste-local-123';
const ACCOUNTS = [
  { uid: 'local-admin', email: 'isaquetrabalho005@gmail.com', name: 'Admin Local', role: 'student' },
  { uid: 'local-personal', email: 'personal@teste.local', name: 'Personal Teste', role: 'instructor', inviteCode: 'PERS01' },
  { uid: 'local-nutri', email: 'nutri@teste.local', name: 'Nutri Teste', role: 'nutritionist', inviteCode: 'NUTR01' },
  {
    uid: 'local-aluno', email: 'aluno@teste.local', name: 'Aluno Teste', role: 'student',
    instructorId: 'local-personal', nutritionistId: 'local-nutri',
    parq: { answers: [false, false, false, false, false, false, false], answeredAt: Date.now() - 20 * 864e5, version: 1 },
    freeWorkoutTermsAcceptedAt: Date.now() - 15 * 864e5,
  },
  { uid: 'local-aluno2', email: 'bia@teste.local', name: 'Bia Teste', role: 'student', instructorId: 'local-personal' },
];

const DAY = 864e5;
const at = (daysAgo, hour) => {
  const d = new Date();
  d.setHours(hour, 0, 0, 0);
  return d.getTime() - daysAgo * DAY;
};

const logged = (exerciseId, exerciseName, muscleGroup, secondaryMuscles, kg, reps, sets = 3) => ({
  exerciseId, exerciseName, muscleGroup, secondaryMuscles,
  sets: Array.from({ length: sets }, () => ({ reps, weightKg: kg, completed: true, type: 'normal' })),
});

const TREINO_A = [
  logged('bench_press', 'Supino reto', 'Peito', ['Tríceps braquial', 'Deltoide anterior'], 40, 10),
  logged('lat_pulldown', 'Puxada frontal', 'Costas', ['Bíceps braquial', 'Romboides'], 35, 10),
  logged('plank', 'Prancha abdominal', 'Abdômen', ['Oblíquos', 'Transverso'], 0, 1),
];
const TREINO_B = [
  logged('squat', 'Agachamento livre', 'Quadríceps', ['Glúteos', 'Eretor da espinha'], 50, 8),
  logged('leg_curl', 'Mesa flexora', 'Posteriores de coxa', ['Gastrocnêmio'], 25, 12),
  logged('calf_raise', 'Panturrilha em pé', 'Panturrilha', ['Sóleo'], 40, 15),
];

const pe = (exerciseId, exerciseName, targetSets, targetReps, restSeconds = 60) => ({
  exerciseId, exerciseName, targetSets, targetReps, targetWeightsKg: '', restSeconds, notes: null,
  replacedExerciseId: null, replacedExerciseName: null,
});

// Treino A com a prescrição do plano: um igual ao prescrito e um com
// mudanças, para o cartão "O que o aluno mudou no treino".
const withPlan = (exercise, plan) => ({ ...exercise, prescription: plan });
const PLAN_A = {
  bench: { ...pe('bench_press', 'Supino reto', 3, '8-12', 90), targetWeightsKg: '40' },
  pull: pe('lat_pulldown', 'Puxada frontal', 3, '10-12'),
  plank: pe('plank', 'Prancha abdominal', 3, '30-45 s'),
};
const TREINO_A_PRESCRITO = [
  withPlan(TREINO_A[0], PLAN_A.bench),
  withPlan(TREINO_A[1], PLAN_A.pull),
  withPlan({ ...TREINO_A[2], sets: Array.from({ length: 3 }, () => ({ reps: 0, weightKg: 0, seconds: 40, completed: true, type: 'normal' })) }, PLAN_A.plank),
];
const TREINO_A_MUDOU = [
  withPlan(logged('bench_press', 'Supino reto', 'Peito', ['Tríceps braquial', 'Deltoide anterior'], 32, 10), PLAN_A.bench),
  withPlan(logged('lat_pulldown', 'Puxada frontal', 'Costas', ['Bíceps braquial', 'Romboides'], 35, 11, 2), PLAN_A.pull),
  withPlan({ ...TREINO_A[2], sets: [] }, PLAN_A.plank),
];
const REST_A_MUDOU = [
  { exerciseId: 'bench_press', exerciseName: 'Supino reto', plannedSeconds: 90, addedSeconds: 0, removedSeconds: 0, skips: 3, skippedSeconds: 180 },
];

async function main() {
  const db = admin.firestore();
  for (const a of ACCOUNTS) {
    await admin.auth().createUser({
      uid: a.uid, email: a.email, password: PASSWORD, displayName: a.name, emailVerified: true,
    });
    const { email, name, role, uid, ...extra } = a;
    await db.doc(`users/${uid}`).set({ uid, name, email, role, createdAt: Date.now(), ...extra });
    console.log(`${role.padEnd(12)} ${email}`);
  }

  // Treinos da Aluno Teste: dois nesta semana (se a semana já começou) e dois
  // na passada.
  const workouts = [
    [1, 'Treino A', TREINO_A_MUDOU, REST_A_MUDOU], [3, 'Treino B', TREINO_B],
    [8, 'Treino A', TREINO_A_PRESCRITO], [10, 'Treino B', TREINO_B],
  ];
  for (const [daysAgo, name, exercises, restAdjustments] of workouts) {
    await db.collection('users/local-aluno/workouts').add({
      userId: 'local-aluno', date: at(daysAgo, 18), name, exercises, durationSeconds: 3000,
      ...(restAdjustments ? { restAdjustments } : {}),
    });
  }

  await db.collection('users/local-aluno/training_plans').add({
    studentUid: 'local-aluno', instructorUid: 'local-personal', title: 'Hipertrofia (teste)',
    instructions: 'Plano de teste do ambiente local.', createdAt: Date.now() - 20 * DAY,
    workouts: [
      { label: 'Treino A', exercises: [pe('bench_press', 'Supino reto', 3, '8-12'), pe('lat_pulldown', 'Puxada frontal', 3, '10-12'), pe('plank', 'Prancha abdominal', 3, '30-45 s')] },
      { label: 'Treino B', exercises: [pe('squat', 'Agachamento livre', 4, '8-10', 90), pe('leg_curl', 'Mesa flexora', 3, '10-12'), pe('calf_raise', 'Panturrilha em pé', 3, '12-15')] },
    ],
  });

  const today = new Date();
  today.setHours(18, 30, 0, 0);
  await db.collection('users/local-aluno/appointments').add({
    instructorUid: 'local-personal', studentUid: 'local-aluno', studentName: 'Aluno Teste',
    title: 'Treino acompanhado', start: today.getTime(), durationMinutes: 60, status: 'scheduled',
  });

  await db.collection('users/local-aluno/nutrition_plans').add({
    studentUid: 'local-aluno', nutritionistUid: 'local-nutri', title: 'Plano alimentar (teste)',
    instructions: 'Beber 2 L de água por dia.', createdAt: Date.now() - 10 * DAY,
    meals: [{ label: 'Café da manhã', description: 'Ovos, pão integral e fruta.' }],
  });
  await db.collection('users/local-aluno/meal_photos').add({
    userId: 'local-aluno', date: at(0, 8), mealType: 'breakfast', imageUrl: '',
  });

  console.log(`senha das contas locais: ${PASSWORD}`);
}

main().catch((err) => { console.error(err); process.exit(1); });
