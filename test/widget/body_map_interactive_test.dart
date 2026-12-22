import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/body_map/logic/muscle_map_logic.dart';
import 'package:newfitness/features/body_map/presentation/body_map_interactive.dart';
import 'package:newfitness/features/body_map/presentation/body_map_share.dart';
import 'package:newfitness/features/body_map/presentation/body_map_view.dart';

const _size = Size(300, 380);

Offset _pointOf(MuscleRegion region) {
  for (var x = 0.0; x < _size.width / 2; x += 2) {
    for (var y = 0.0; y < _size.height; y += 2) {
      if (bodyMapRegionAt(Offset(x, y), _size) == region) return Offset(x, y);
    }
  }
  throw StateError('sem ponto para $region');
}

Widget _app({bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(400, 800),
      disableAnimations: reduceMotion,
    ),
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: _size,
          child: InteractiveBodyMap(
            intensities: const {MuscleRegion.chest: 1, MuscleRegion.abs: 0.4},
            color: Colors.green,
            balloonFor: (r) => '${r.label} · teste',
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('toque no músculo mostra o balão; toque fora fecha', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(find.byKey(const Key('body-map-touch')));

    await tester.tapAt(origin + _pointOf(MuscleRegion.chest));
    await tester.pump(kDoubleTapTimeout); // espera o "toque duplo" expirar
    await tester.pumpAndSettle();
    expect(find.text('Peito · teste'), findsOneWidget);
    final view = tester.widget<BodyMapView>(find.byType(BodyMapView));
    expect(view.selected, MuscleRegion.chest);

    await tester.tapAt(origin + const Offset(1, 1));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('body-map-balloon')), findsNothing);
  });

  testWidgets('zoom pelo botão liga o "afastar"', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    IconButton btn(String k) => tester.widget<IconButton>(find.byKey(Key(k)));
    expect(btn('body-map-zoom-out').onPressed, isNull);
    await tester.tap(find.byKey(const Key('body-map-zoom-in')));
    await tester.pumpAndSettle();
    expect(btn('body-map-zoom-out').onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('body-map-zoom-out')));
    await tester.pumpAndSettle();
    expect(btn('body-map-zoom-out').onPressed, isNull);
  });

  testWidgets('com "remover animações", o mapa já aparece pronto', (
    tester,
  ) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('cartão de compartilhar mostra os músculos da semana', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 23, 18);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: BodyMapShareCard(
            now: now,
            data: MuscleMapData(
              weekSets: const {MuscleRegion.chest: 6, MuscleRegion.biceps: 3},
              lastTrained: {MuscleRegion.chest: now},
              hasHistory: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Meu mapa muscular'), findsOneWidget);
    expect(find.text('Semana de 21/12'), findsOneWidget);
    expect(find.text('2 músculos · 9 séries'), findsOneWidget);
    expect(find.text('Peito'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
