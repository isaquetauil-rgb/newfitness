import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/gym/presentation/gym_panel_demo_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('demo do painel da academia abre (${brightness.name})', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const GymPanelDemoScreen(),
        ),
      );
      expect(find.byKey(const Key('gym-demo-banner')), findsOneWidget);
      expect(find.text('71% treinaram esta semana'), findsOneWidget);
      expect(find.text('Quem precisa de atenção'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
