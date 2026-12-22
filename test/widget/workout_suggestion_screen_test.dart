import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/exercises/logic/exercise_provider.dart';
import 'package:newfitness/features/instructor/logic/custom_exercise_provider.dart';
import 'package:newfitness/features/progress/logic/progress_record_provider.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/features/workout/presentation/workout_screen.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/models/exercise_progress_record.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

import '../helpers/mocks.dart';

/// Sugestão de carga na tela de treino: campos já vêm preenchidos, o (i)
/// explica o número e o aluno pode editar.
void main() {
  late MockFirestoreService firestoreService;
  late MockAuthService authService;
  late StreamController<User?> authState;
  late WorkoutProvider workoutProvider;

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

  const supino = Exercise(
    id: 'supino_reto',
    name: 'Supino reto',
    muscleGroup: 'Peito',
    equipment: 'Barra',
    description: '',
    videoUrl: '',
    loadUnit: 'kg',
  );

  const prescription = PlanExercise(
    exerciseId: 'supino_reto',
    exerciseName: 'Supino reto',
    targetSets: 3,
    targetReps: '8-12',
  );

  final history = [
    Workout(
      id: 'w1',
      userId: 'u1',
      date: DateTime(2026, 1, 1),
      exercises: [
        LoggedExercise(
          exerciseId: 'supino_reto',
          exerciseName: 'Supino reto',
          sets: [
            for (final r in [12, 12, 12])
              WorkoutSet(reps: r, weightKg: 40, completed: true),
          ],
        ),
      ],
    ),
  ];

  setUp(() {
    firestoreService = MockFirestoreService();
    authService = MockAuthService();
    authState = StreamController<User?>.broadcast();
    when(() => authService.authStateChanges)
        .thenAnswer((_) => authState.stream);
    when(() => firestoreService.watchExercises())
        .thenAnswer((_) => Stream.value(const [supino]));
    when(() => firestoreService.seedExercise(any())).thenAnswer((_) async {});
    when(() => firestoreService.watchWorkouts('u1'))
        .thenAnswer((_) => Stream.value(history));
    when(() => firestoreService.getUserProfile('u1')).thenAnswer(
      (_) async => const UserProfile(uid: 'u1', name: 'Ana', email: 'a@x.com'),
    );
    // Marca anterior: 40 kg de carga e 1RM estimado de 56 kg (40 × 12).
    when(() => firestoreService.watchProgressRecords('u1')).thenAnswer(
      (_) => Stream.value([
        ExerciseProgressRecord(
          exerciseId: 'supino_reto',
          exerciseName: 'Supino reto',
          bestLoadKg: 40,
          lastLoadKg: 40,
          lastPerformedAt: DateTime(2026, 1, 1),
          totalSessions: 1,
          bestE1rmKg: 56,
        ),
      ]),
    );
    when(() => firestoreService.saveWorkout(any()))
        .thenAnswer((_) async => 'w2');
    when(() => firestoreService.recordExerciseProgress(any()))
        .thenAnswer((_) async {});
    when(() => firestoreService.mergeAchievements(any(), any()))
        .thenAnswer((_) async {});
    // Tela inicial do treino, depois de finalizar.
    when(() => firestoreService.watchTrainingPlans(any()))
        .thenAnswer((_) => Stream.value(const []));
    workoutProvider = WorkoutProvider(firestoreService: firestoreService);
  });

  tearDown(() => authState.close());

  Future<void> pump(WidgetTester tester) async {
    final user = MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => user.email).thenReturn('a@x.com');
    when(() => user.emailVerified).thenReturn(true);
    final auth = AuthProvider(
      authService: authService,
      firestoreService: firestoreService,
    );
    authState.add(user);
    await tester.pump();

    workoutProvider.startFromPlan(
      'u1',
      TrainingPlan(
        id: 'p1',
        studentUid: 'u1',
        instructorUid: 'i1',
        title: 'Hipertrofia',
        createdAt: DateTime(2026),
        workouts: [
          const TrainingSubWorkout(label: 'A', exercises: [prescription]),
        ],
      ),
      0,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<WorkoutProvider>.value(value: workoutProvider),
          ChangeNotifierProvider(
            create: (_) => ExerciseProvider(firestoreService: firestoreService),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                TrainingPlanProvider(firestoreService: firestoreService),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CustomExerciseProvider(firestoreService: firestoreService),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                ProgressRecordProvider(firestoreService: firestoreService),
          ),
        ],
        child: const MaterialApp(home: WorkoutScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> fieldTexts(WidgetTester tester) => [
    for (final f in tester.widgetList<TextField>(find.byType(TextField)))
      f.controller!.text,
  ];

  testWidgets('campos vêm com a sugestão e o (i) explica', (tester) async {
    await pump(tester);

    expect(find.text('Sugestão de hoje: 42,5 kg × 8'), findsOneWidget);
    expect(fieldTexts(tester), ['42,5', '8', '42,5', '8', '42,5', '8']);

    await tester.tap(find.byTooltip('Por que essa carga?'));
    await tester.pumpAndSettle();
    expect(find.text('Por que essa carga?'), findsWidgets);
    expect(find.textContaining('Suba para 42,5 kg'), findsOneWidget);
  });

  testWidgets('aluno edita livremente e a sugestão vira o realizado', (
    tester,
  ) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField).first, '45');
    await tester.pump();
    final set = workoutProvider.activeWorkout!.exercises.single.sets.first;
    expect(set.weightKg, 45);
    expect(set.suggested, isFalse);
    // As outras séries continuam só sugestão: não contam se o aluno parar.
    final kept = WorkoutProvider.withoutEmptySets(
      workoutProvider.activeWorkout!.exercises,
    ).single.sets;
    expect(kept, hasLength(1));
  });

  testWidgets('marcar sem reps: aviso e a série continua desmarcada', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).at(1), '');
    await tester.pump();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(
      find.text('Preencha as repetições antes de marcar.'),
      findsOneWidget,
    );
    expect(
      workoutProvider.activeWorkout!.exercises.single.sets.first.completed,
      isFalse,
    );
  });

  testWidgets('calculadora: botão abre a folha e o peso digitado não muda', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).first, '30,2');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('plates-0-0')));
    await tester.pumpAndSettle();
    expect(find.text('Anilhas para 30,2 kg'), findsOneWidget);
    // Aviso abaixo da série: não fecha com as anilhas (barra de 20 kg).
    expect(find.byKey(const ValueKey('plates-hint-0-0')), findsOneWidget);
    expect(find.textContaining('O mais perto é 30 kg'), findsWidgets);
    // Fechar sem "Usar": o peso fica 30,2.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(
      workoutProvider.activeWorkout!.exercises.single.sets.first.weightKg,
      30.2,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '30,2',
    );
  });

  testWidgets('gerar aquecimento e trocar o tipo da série', (tester) async {
    await pump(tester);

    // Carga de trabalho sugerida: 42,5 kg → aquecimento 17,5 / 25 / 35.
    final button = find.byKey(const ValueKey('generate-warmup'));
    await tester.ensureVisible(button);
    // Tira o botão de baixo do "Finalizar treino" flutuante.
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('warmup-option-3')));
    await tester.pumpAndSettle();
    final sets = workoutProvider.activeWorkout!.exercises.single.sets;
    expect(sets.where((s) => s.isWarmup).map((s) => s.weightKg), [
      17.5,
      25,
      35,
    ]);
    expect(find.text('A'), findsNWidgets(3));
    expect(find.text('3 séries de aquecimento adicionadas.'), findsOneWidget);

    // A 1ª série de trabalho (índice 3) vira drop: aparece "1D".
    final menu = find.byKey(const ValueKey('set-type-0-3'));
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop').last);
    await tester.pumpAndSettle();
    expect(sets[3].type, SetType.drop);
    expect(find.text('1D'), findsOneWidget);
  });

  testWidgets('recorde: banner + vibração e resumo lista os recordes', (
    tester,
  ) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pump(tester);

    // 42,5 kg × 8 (sugestão) > 40 kg: recorde de carga. 1RM 53,8 < 56: não.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.byKey(const ValueKey('record-banner')), findsOneWidget);
    expect(find.text('Novo recorde! maior carga: 42,5 kg'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.lightImpact'));

    // A segunda série com a mesma carga não comemora de novo.
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const ValueKey('record-banner')), findsNothing);
    expect(workoutProvider.updateSet(0, 1, completed: true), isEmpty);
    await tester.pump();
    expect(find.byKey(const ValueKey('record-banner')), findsNothing);

    workoutProvider.skipRest();
    await tester.tap(find.text('Finalizar treino'));
    await tester.pumpAndSettle();
    // A série sugerida e não marcada não vai para o histórico: avisa.
    expect(find.byKey(const Key('unmarked-sets-dialog')), findsOneWidget);
    expect(find.text('1 série não foi marcada'), findsOneWidget);
    await tester.tap(find.byKey(const Key('unmarked-back')));
    await tester.pumpAndSettle();
    expect(find.text('Treino salvo!'), findsNothing);
    expect(workoutProvider.activeWorkout, isNotNull);
    await tester.tap(find.text('Finalizar treino'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unmarked-save-anyway')));
    await tester.pumpAndSettle();
    // Primeiro recorde do histórico: aviso de conquista antes do resumo.
    expect(find.text('Conquista desbloqueada!'), findsOneWidget);
    expect(find.text('Primeiro recorde'), findsOneWidget);
    await tester.tap(find.text('Boa!'));
    await tester.pumpAndSettle();
    expect(find.text('Treino salvo!'), findsOneWidget);
    expect(find.text('Recorde de hoje'), findsOneWidget);
    expect(find.text('Supino reto: carga 42,5 kg'), findsOneWidget);
  });
}
