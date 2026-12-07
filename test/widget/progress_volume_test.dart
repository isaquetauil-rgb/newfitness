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
    expect(find.text('Você já levantou'), findsOneWidget);
    expect(find.text('18,1 mil kg'), findsOneWidget);
    expect(find.text('em 3 treinos'), findsOneWidget);
    expect(find.textContaining('O peso de 3 elefantes'), findsOneWidget);
    expect(find.text('Média por treino'), findsOneWidget);
    expect(find.text('Melhor treino'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
