import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/workout/data/active_workout_store.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

import '../helpers/mocks.dart';

const _exercise = Exercise(
  id: 'e1',
  name: 'Supino',
  muscleGroup: 'Peito',
  equipment: 'Barra',
  description: '',
  videoUrl: '',
);

void main() {
  group('waitOrQueue', () {
    test('servidor confirmou: true', () async {
      expect(await waitOrQueue(Future<void>.value()), isTrue);
    });

    test('sem resposta (sem internet): false depois da espera', () {
      fakeAsync((async) {
        bool? result;
        waitOrQueue(Completer<void>().future).then((v) => result = v);
        async.elapse(offlineWriteWait - const Duration(seconds: 1));
        expect(result, isNull);
        async.elapse(const Duration(seconds: 2));
        expect(result, isFalse);
      });
    });

    test('erro de verdade continua sendo lançado', () {
      expect(
        waitOrQueue(Future<void>.error(StateError('sem permissão'))),
        throwsStateError,
      );
    });
  });

  group('finalizar treino sem internet', () {
    setUpAll(registerTestFallbackValues);

    test('não trava: salva no celular e avisa', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = LocalPrefs(await SharedPreferences.getInstance());
      final service = MockFirestoreService();
      // O Firestore nunca confirma (sem sinal na academia).
      when(() => service.saveWorkout(any()))
          .thenAnswer((_) => Completer<String>().future);
      when(() => service.recordExerciseProgress(any()))
          .thenAnswer((_) async {});

      final provider =
          WorkoutProvider(
              firestoreService: service,
              store: ActiveWorkoutStore(prefs),
            )
            ..startWorkout('u1')
            ..addExercise(_exercise)
            ..updateSet(0, 0, reps: 10, weightKg: 20, completed: true);

      final result = await provider.finishWorkout();

      expect(result, WorkoutFinishResult.saved);
      expect(provider.lastSavedOffline, isTrue);
      expect(provider.activeWorkout, isNull);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('com internet não mostra o aviso', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = LocalPrefs(await SharedPreferences.getInstance());
      final service = MockFirestoreService();
      when(() => service.saveWorkout(any())).thenAnswer((_) async => 'w1');
      when(() => service.recordExerciseProgress(any()))
          .thenAnswer((_) async {});

      final provider =
          WorkoutProvider(
              firestoreService: service,
              store: ActiveWorkoutStore(prefs),
            )
            ..startWorkout('u1')
            ..addExercise(_exercise)
            ..updateSet(0, 0, reps: 10, weightKg: 20, completed: true);

      expect(await provider.finishWorkout(), WorkoutFinishResult.saved);
      expect(provider.lastSavedOffline, isFalse);
    });
  });
}
