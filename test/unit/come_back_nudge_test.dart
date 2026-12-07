import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/notifications/logic/come_back_nudge.dart';

void main() {
  final last = DateTime(2026, 12, 7, 19, 30); // segunda à noite

  test('avisa 3 dias depois, às 18h', () {
    final n = comeBackNudge(
      lastWorkout: last,
      weekStreak: 0,
      now: DateTime(2026, 12, 7, 20),
    )!;
    expect(n.at, DateTime(2026, 12, 10, 18));
    expect(n.title, '💪 Bora voltar?');
  });

  test('com sequência, fala da sequência', () {
    final n = comeBackNudge(
      lastWorkout: last,
      weekStreak: 4,
      now: DateTime(2026, 12, 8),
    )!;
    expect(n.title, contains('4 semanas'));
  });

  test('horário já passou: não agenda', () {
    expect(
      comeBackNudge(
        lastWorkout: last,
        weekStreak: 0,
        now: DateTime(2026, 12, 10, 18, 1),
      ),
      isNull,
    );
  });
}
