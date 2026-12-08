import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/home/logic/home_widget_data.dart';
import 'package:newfitness/shared/models/workout.dart';

Workout _w(DateTime d) =>
    Workout(id: '${d.millisecondsSinceEpoch}', userId: 'u', date: d);

void main() {
  // Terça, 8/12/2026.
  final now = DateTime(2026, 12, 8, 15);

  test('sem treinos convida a começar', () {
    final d = HomeWidgetData.from(const [], now, weeklyGoal: 3);
    expect(d.title, '0 de 3 treinos na semana');
    expect(d.detail, 'Bora começar? 💪');
    expect(d.progress, 0);
  });

  test('conta a semana e mostra o último treino', () {
    final d = HomeWidgetData.from(
      [_w(DateTime(2026, 12, 7, 9))],
      now,
      weeklyGoal: 3,
    );
    expect(d.title, '1 de 3 treinos na semana');
    expect(d.detail, 'Último treino: ontem');
    expect(d.progress, 33);
  });

  test('meta batida', () {
    final d = HomeWidgetData.from(
      [_w(DateTime(2026, 12, 7)), _w(DateTime(2026, 12, 8, 7))],
      now,
      weeklyGoal: 2,
    );
    expect(d.title, 'Meta da semana batida! 🎉');
    expect(d.progress, 100);
  });

  test('sequência de semanas aparece no lugar do último treino', () {
    final d = HomeWidgetData.from(
      [
        _w(DateTime(2026, 12, 8, 7)),
        _w(DateTime(2026, 12, 1)),
        _w(DateTime(2026, 11, 24)),
      ],
      now,
      weeklyGoal: 1,
    );
    expect(d.detail, startsWith('🔥 '));
    expect(d.detail, contains('semanas seguidas'));
  });

  test('há N dias', () {
    final d = HomeWidgetData.from(
      [_w(DateTime(2026, 11, 20))],
      now,
      weeklyGoal: 3,
    );
    expect(d.detail, 'Último treino: há 18 dias');
  });
}
