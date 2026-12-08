import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/progress/presentation/workout_details.dart';
import 'package:newfitness/shared/models/workout.dart';

void main() {
  final at = DateTime(2026, 12, 8, 10);

  group('CoachComment', () {
    test('vai e volta pelo mapa do treino', () {
      final w = Workout(
        id: 'w1',
        userId: 'u1',
        date: at,
        coachComment: CoachComment(
          text: 'Mandou bem',
          authorName: 'Isaque',
          at: at,
        ),
      );
      final back = Workout.fromMap('w1', w.toMap());
      expect(back.coachComment?.text, 'Mandou bem');
      expect(back.coachComment?.authorName, 'Isaque');
      expect(back.coachComment?.at, at);
    });

    test('sem comentário não grava o campo', () {
      final w = Workout(id: 'w1', userId: 'u1', date: at);
      expect(w.toMap().containsKey('coachComment'), isFalse);
      expect(Workout.fromMap('w1', w.toMap()).coachComment, isNull);
    });

    test('texto vazio ou formato errado vira nulo', () {
      expect(CoachComment.fromMapOrNull({'text': '  '}), isNull);
      expect(CoachComment.fromMapOrNull('oi'), isNull);
      expect(
        CoachComment.fromMapOrNull({'text': 'oi'})?.authorName,
        'Personal',
      );
    });

    test('copyWith mantém o comentário', () {
      final w = Workout(
        id: 'w1',
        userId: 'u1',
        date: at,
        coachComment: CoachComment(text: 'x', authorName: 'a', at: at),
      );
      expect(w.copyWith(name: 'Novo').coachComment?.text, 'x');
    });
  });

  testWidgets('detalhes mostram o comentário e o botão só para o personal', (
    tester,
  ) async {
    final w = Workout(
      id: 'w1',
      userId: 'u1',
      date: at,
      coachComment: CoachComment(
        text: 'Sobe 2 kg',
        authorName: 'Isaque',
        at: at,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WorkoutDetails(workout: w)),
      ),
    );
    expect(find.text('Sobe 2 kg'), findsOneWidget);
    expect(find.text('Comentário de Isaque'), findsOneWidget);
    expect(find.byKey(const ValueKey('comment-workout-w1')), findsNothing);

    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkoutDetails(workout: w, onComment: () => tapped = true),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('comment-workout-w1')));
    expect(tapped, isTrue);
    expect(find.text('Editar comentário'), findsOneWidget);
  });
}
