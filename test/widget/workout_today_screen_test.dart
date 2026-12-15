import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/exercises/logic/exercise_provider.dart';
import 'package:newfitness/features/instructor/logic/custom_exercise_provider.dart';
import 'package:newfitness/features/instructor/logic/student_set_changes.dart';
import 'package:newfitness/features/instructor/presentation/copy_plan_dialog.dart';
import 'package:newfitness/features/instructor/presentation/student_reports.dart';
import 'package:newfitness/features/progress/logic/progress_record_provider.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/features/workout/presentation/workout_screen.dart';
import 'package:newfitness/features/workout/presentation/workout_summary_dialog.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/models/plan_template.dart';
import 'package:newfitness/shared/models/rest_adjustment.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/models/workout.dart';

import '../helpers/mocks.dart';

/// Treino do dia no topo da aba, mudar a ordem dos exercícios durante o
/// treino e os relatórios do personal.
void main() {
  late MockFirestoreService db;
  late MockAuthService authService;
  late StreamController<User?> authState;
  late WorkoutProvider workouts;

  const supino = PlanExercise(
    exerciseId: 'supino',
    exerciseName: 'Supino reto',
    targetSets: 3,
    targetReps: '10',
  );
  const testa = PlanExercise(
    exerciseId: 'testa',
    exerciseName: 'Tríceps testa',
    targetSets: 3,
    targetReps: '12',
  );
  TrainingPlan plan({List<int>? weekdays}) => TrainingPlan(
    id: 'p1',
    studentUid: 'u1',
    instructorUid: 'i1',
    title: 'Hipertrofia',
    createdAt: DateTime(2026),
    workouts: [
      TrainingSubWorkout(
        label: 'Peito e tríceps',
        exercises: const [supino, testa],
        weekdays: weekdays,
      ),
      const TrainingSubWorkout(label: 'Pernas', exercises: [supino]),
    ],
  );

  setUpAll(() {
    registerTestFallbackValues();
    registerFallbackValue(
      const Exercise(
        id: '',
        name: '',
        muscleGroup: '',
        equipment: '',
        description: '',
        videoUrl: '',
      ),
    );
  });

  setUp(() {
    db = MockFirestoreService();
    authService = MockAuthService();
    authState = StreamController<User?>.broadcast();
    when(() => authService.authStateChanges)
        .thenAnswer((_) => authState.stream);
    when(() => db.watchExercises()).thenAnswer((_) => Stream.value(const []));
    when(() => db.seedExercise(any())).thenAnswer((_) async {});
    when(() => db.watchWorkouts('u1'))
        .thenAnswer((_) => Stream.value(const []));
    when(() => db.getUserProfile('u1')).thenAnswer(
      (_) async => const UserProfile(uid: 'u1', name: 'Ana', email: 'a@x.com'),
    );
    when(() => db.watchProgressRecords('u1'))
        .thenAnswer((_) => Stream.value(const []));
    when(() => db.savePlanExerciseOrder(any(), any(), any(), any()))
        .thenAnswer((_) async {});
    workouts = WorkoutProvider(firestoreService: db);
  });
  tearDown(() => authState.close());

  Future<void> pump(WidgetTester tester, TrainingPlan p) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => db.watchTrainingPlans('u1'))
        .thenAnswer((_) => Stream.value([p]));
    final user = MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => user.email).thenReturn('a@x.com');
    when(() => user.emailVerified).thenReturn(true);
    final auth = AuthProvider(authService: authService, firestoreService: db);
    authState.add(user);
    await tester.pump();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<WorkoutProvider>.value(value: workouts),
          ChangeNotifierProvider(
            create: (_) => TrainingPlanProvider(firestoreService: db),
          ),
          ChangeNotifierProvider(
            create: (_) => ExerciseProvider(firestoreService: db),
          ),
          ChangeNotifierProvider(
            create: (_) => CustomExerciseProvider(firestoreService: db),
          ),
          ChangeNotifierProvider(
            create: (_) => ProgressRecordProvider(firestoreService: db),
          ),
        ],
        child: const MaterialApp(home: WorkoutScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('treino de hoje aparece no topo e começa com um toque', (
    tester,
  ) async {
    await pump(tester, plan(weekdays: [DateTime.now().weekday]));
    expect(find.byKey(const ValueKey('today-workout')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('start-today-workout')));
    await tester.pumpAndSettle();
    expect(workouts.activeWorkout!.source!.subWorkoutLabel, 'Peito e tríceps');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem treino marcado para hoje, a tela é a de sempre', (
    tester,
  ) async {
    await pump(tester, plan());
    expect(find.byKey(const ValueKey('today-workout')), findsNothing);
    expect(find.text('Nenhum treino em andamento'), findsOneWidget);
  });

  testWidgets('descer o exercício guarda a ordem; voltar apaga', (
    tester,
  ) async {
    await pump(tester, plan());
    workouts.startFromPlan('u1', plan(), 0);
    await tester.pumpAndSettle();
    const restore = ValueKey('restore-teacher-order');
    expect(find.byKey(restore), findsNothing);

    await tester.tap(find.byKey(const ValueKey('move-down-0')));
    await tester.pumpAndSettle();
    expect(workouts.planOrderNow, ['testa', 'supino']);
    verify(
      () => db.savePlanExerciseOrder('u1', 'p1', 'Peito e tríceps', [
        'testa',
        'supino',
      ]),
    ).called(1);

    await tester.tap(find.byKey(restore));
    await tester.pumpAndSettle();
    expect(workouts.planOrderNow, ['supino', 'testa']);
    expect(find.byKey(restore), findsNothing);
    verify(() => db.savePlanExerciseOrder('u1', 'p1', 'Peito e tríceps', null))
        .called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('personal aceita a mudança de séries', (tester) async {
    StudentSetChange? accepted;
    final change = StudentSetChange(
      plan: plan(),
      workoutLabel: 'Peito e tríceps',
      exercise: testa,
      sets: 4,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SetChangesCard(
            changes: [change],
            onAccept: (c) async => accepted = c,
          ),
        ),
      ),
    );
    expect(find.textContaining('Você passou 3'), findsOneWidget);
    await tester.tap(find.text('Aceitar mudança'));
    await tester.pumpAndSettle();
    expect(accepted, change);
  });

  testWidgets('relatório de descanso mostra dia, exercício e quanto', (
    tester,
  ) async {
    final workout = Workout(
      id: 'w',
      userId: 'u1',
      date: DateTime(2026, 12, 14),
      restAdjustments: const [
        RestAdjustment(
          exerciseId: 'testa',
          exerciseName: 'Tríceps testa',
          plannedSeconds: 60,
          addedSeconds: 30,
          skips: 2,
          skippedSeconds: 40,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RestReportCard(workouts: [workout])),
      ),
    );
    await tester.tap(find.text('Relatório de descanso'));
    await tester.pumpAndSettle();
    expect(find.text('14/12'), findsOneWidget);
    expect(find.text('+30 s · pulou 2x (faltavam 40 s)'), findsOneWidget);
  });

  testWidgets('copiar só um treino do plano', (tester) async {
    PlanTemplate? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await showCopyPlanDialog(context, plan()),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Só Pernas'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('copy-plan-next')));
    await tester.pumpAndSettle();
    expect(result!.title, 'Pernas');
    expect(result!.workouts.map((w) => w.label), ['Pernas']);
  });

  testWidgets('resumo do treino oferece a foto', (tester) async {
    var photo = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showWorkoutSummary(
              context,
              saved: Workout(id: 'w', userId: 'u1', date: DateTime(2026)),
              records: const [],
              history: const [],
              onShare: () {},
              onPhoto: () => photo = true,
              onOpenHistory: () {},
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('summary-photo')));
    await tester.pumpAndSettle();
    expect(photo, isTrue);
  });
}
