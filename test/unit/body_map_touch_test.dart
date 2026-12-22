import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/body_map/logic/muscle_map_logic.dart';
import 'package:newfitness/features/body_map/presentation/body_map_view.dart';

void main() {
  final now = DateTime(2026, 12, 23, 18); // quarta-feira
  MuscleMapData data() => MuscleMapData(
    weekSets: const {MuscleRegion.chest: 6, MuscleRegion.biceps: 1.5},
    lastTrained: {
      MuscleRegion.chest: now.subtract(const Duration(hours: 20)),
      MuscleRegion.biceps: now.subtract(const Duration(hours: 20)),
      MuscleRegion.calves: now.subtract(const Duration(days: 12)),
      MuscleRegion.quadriceps: now.subtract(const Duration(days: 3)),
    },
    hasHistory: true,
  );

  group('balão', () {
    test('semana: séries com vírgula e "nesta semana"', () {
      final d = data();
      expect(
        muscleBalloonText(MuscleRegion.chest, BodyMapMode.weekVolume, d, now),
        'Peito · 6 séries nesta semana',
      );
      expect(
        muscleBalloonText(MuscleRegion.biceps, BodyMapMode.weekVolume, d, now),
        'Bíceps · 1,5 séries nesta semana',
      );
      expect(
        muscleBalloonText(MuscleRegion.calves, BodyMapMode.weekVolume, d, now),
        'Panturrilha · nenhuma série nesta semana',
      );
    });

    test('recuperando: aluno x personal', () {
      final d = data();
      expect(
        muscleBalloonText(MuscleRegion.biceps, BodyMapMode.recovering, d, now),
        'Bíceps · treinado há 20 h, ainda recuperando',
      );
      expect(
        muscleBalloonText(
          MuscleRegion.biceps,
          BodyMapMode.recovering,
          d,
          now,
          coach: true,
        ),
        'Bíceps · treinado há 20 h, em recuperação',
      );
      expect(
        muscleBalloonText(
          MuscleRegion.quadriceps,
          BodyMapMode.recovering,
          d,
          now,
        ),
        'Quadríceps · treinado há 3 dias, já recuperado',
      );
    });

    test('esquecidos: "Hora de voltar!" só para o aluno', () {
      final d = data();
      expect(
        muscleBalloonText(MuscleRegion.calves, BodyMapMode.forgotten, d, now),
        'Panturrilha · 12 dias sem treino. Hora de voltar!',
      );
      expect(
        muscleBalloonText(
          MuscleRegion.calves,
          BodyMapMode.forgotten,
          d,
          now,
          coach: true,
        ),
        'Panturrilha · 12 dias sem treino',
      );
      expect(
        muscleBalloonText(MuscleRegion.chest, BodyMapMode.forgotten, d, now),
        'Peito · treinado há 20 h',
      );
    });
  });

  test('ordem de preenchimento: mais forte primeiro, empate pelo enum', () {
    expect(
      fillOrder(const {
        MuscleRegion.calves: 0.3,
        MuscleRegion.chest: 1,
        MuscleRegion.abs: 0.3,
        MuscleRegion.biceps: 0,
      }),
      [MuscleRegion.chest, MuscleRegion.abs, MuscleRegion.calves],
    );
  });

  test('layout: frente à esquerda, costas à direita, dentro do quadro', () {
    const size = Size(300, 380);
    final l = bodyMapLayout(size, const [
      Rect.fromLTWH(0, 0, 100, 200),
      Rect.fromLTWH(50, 10, 100, 200),
    ]);
    expect(l[0].offset.dx, lessThan(l[1].offset.dx));
    for (final t in l) {
      expect(t.offset.dx, greaterThanOrEqualTo(0));
      expect(t.offset.dx + 100 * t.scale, lessThanOrEqualTo(300.001));
      expect(t.offset.dy + 200 * t.scale, lessThanOrEqualTo(380.001));
    }
    // O ponto de volta para o desenho original.
    final back = l[1];
    final screen = back.offset + const Offset(10, 20) * back.scale;
    expect(back.toSource(screen), const Offset(60, 30));
  });

  for (final female in [false, true]) {
    test(
      'toque acha o músculo certo (${female ? 'feminino' : 'masculino'})',
      () {
        const size = Size(300, 380);
        final front = <MuscleRegion>{};
        final back = <MuscleRegion>{};
        for (var x = 0.0; x < size.width; x += 3) {
          for (var y = 0.0; y < size.height; y += 3) {
            final r = bodyMapRegionAt(Offset(x, y), size, female: female);
            if (r == null) continue;
            (x < size.width / 2 ? front : back).add(r);
          }
        }
        expect(front, containsAll([MuscleRegion.chest, MuscleRegion.abs]));
        expect(
          back,
          containsAll([MuscleRegion.upperBack, MuscleRegion.gluteal]),
        );
        expect(front.contains(MuscleRegion.gluteal), isFalse);
        expect(bodyMapRegionAt(Offset.zero, size, female: female), isNull);
      },
    );
  }
}
