import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/progress/logic/volume_comparison.dart';
import 'package:newfitness/features/progress/presentation/progress_screen.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';
import 'package:newfitness/shared/utils/format.dart';

import '../helpers/mocks.dart';

class _MockAuth extends Mock implements AuthProvider {}

void main() {
  setUpAll(registerTestFallbackValues);

  group('formatKgCompact', () {
    test('até 10 mil, número cheio; depois "mil kg" e "mi kg"', () {
      expect(formatKgCompact(850), '850 kg');
      expect(formatKgCompact(8190), '8.190 kg');
      expect(formatKgCompact(48175), '48,2 mil kg');
      expect(formatKgCompact(46000), '46 mil kg');
      expect(formatKgCompact(1250000), '1,25 mi kg');
    });

    test('eixo do gráfico curto', () {
      expect(formatAxisKg(0), '0');
      expect(formatAxisKg(2500), '2,5 mil');
      expect(formatAxisKg(10000), '10 mil');
    });
  });

  test('carros do jeito que se fala', () {
    expect(carPhrase(4818), 'quase 5 carros');
    expect(carPhrase(6049), '6 carros');
    expect(carPhrase(2162), 'mais de 2 carros');
    // Emoji combina com a comparação: moto não é carro.
    expect(carPhrase(440), '3 motos');
    expect(carPhraseEmoji(440), '🏍️');
    expect(carPhraseEmoji(4818), '🚗');
    expect(carPhrase(950), '1 carro');
    expect(carPhrase(300), '2 motos');
    expect(roundForDisplay(4818), 4800);
    expect(roundForDisplay(347), 350);
  });

  group('VolumeComparison', () {
    test('48 mil kg ≈ 4 ônibus (maior que cabe 2 vezes)', () {
      final c = VolumeComparison.pick(48175)!;
      expect(c.singular, 'ônibus');
      expect(c.describe(48175), '≈ 4 ônibus');
    });

    test('8 mil kg ≈ 3,5 rinocerontes; pouco volume ainda compara', () {
      expect(VolumeComparison.pick(8190)!.describe(8190), '≈ 3,5 rinocerontes');
      expect(
        VolumeComparison.pick(60)!.describe(60),
        '≈ 1,5 cachorros grandes',
      );
      expect(VolumeComparison.pick(10), isNull);
    });

    test('muito volume vira baleia-azul', () {
      expect(
        VolumeComparison.pick(600000)!.describe(600000),
        '≈ 4 baleias-azuis',
      );
    });
  });

  testWidgets('Progresso mostra o volume em destaque com comparação', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final auth = _MockAuth();
    final user = MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => auth.user).thenReturn(user);
    final firestore = MockFirestoreService();
    Workout w(int day, double kg) => Workout(
      id: 'w$day',
      userId: 'u1',
      date: DateTime(2026, 11, day),
      name: 'Treino $day',
      exercises: [
        LoggedExercise(
          exerciseId: 'agacho',
          exerciseName: 'Agachamento',
          sets: [WorkoutSet(reps: 10, weightKg: kg / 10, completed: true)],
        ),
      ],
    );
    when(
      () => firestore.watchWorkouts('u1'),
    ).thenAnswer((_) => Stream.value([w(23, 5124), w(24, 4833), w(28, 8190)]));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(
            create: (_) => WorkoutProvider(firestoreService: firestore),
          ),
        ],
        child: const MaterialApp(home: ProgressScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('volume-hero')), findsOneWidget);
    expect(find.text('Cada treino seu move'), findsOneWidget);
    // Média 6.049 kg → "≈ 6.000 kg", "6 carros".
    expect(find.text('≈ 6.000 kg'), findsOneWidget);
    expect(find.text('🚗  6 carros'), findsOneWidget);
    expect(find.text('Total: 18,1 mil kg em 3 treinos'), findsOneWidget);
    // Sem ônibus, cimento nem comparação em cada treino.
    expect(find.textContaining('ônibus'), findsNothing);
    expect(find.textContaining('cimento'), findsNothing);
    expect(find.textContaining('carros populares'), findsNothing);

    await tester.tap(find.byKey(const Key('volume-help')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('volume-help-sheet')), findsOneWidget);
    expect(find.text('Exemplo do seu treino: Agachamento'), findsOneWidget);
    expect(find.text('10 repetições × 819 kg = 8.190 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('exemplo da conta', () {
    final ex = volumeExampleOf(
      Workout(
        id: 'w',
        userId: 'u1',
        date: DateTime(2026),
        name: 'Costas',
        exercises: [
          LoggedExercise(
            exerciseId: 'rosca',
            exerciseName: 'Rosca direta na polia',
            sets: [
              WorkoutSet(reps: 12, weightKg: 10, type: SetType.warmup),
              WorkoutSet(reps: 9, weightKg: 25, completed: true),
              WorkoutSet(reps: 9, weightKg: 30, completed: true),
              WorkoutSet(reps: 9, weightKg: 25, completed: true),
            ],
          ),
          LoggedExercise(
            exerciseId: 'martelo',
            exerciseName: 'Rosca martelo',
            sets: [WorkoutSet(reps: 11, weightKg: 12, completed: true)],
          ),
        ],
      ),
    )!;
    expect(ex.exerciseName, 'Rosca direta na polia');
    expect(ex.terms, [(9, 25.0), (9, 30.0), (9, 25.0)]);
    expect(ex.totalKg, 720);
  });
}
