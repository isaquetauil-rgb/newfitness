import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/app/widgets/meal_thumbnail.dart';

void main() {
  testWidgets('foto sem endereço vira quadro com ícone, sem erro', (
    tester,
  ) async {
    for (final url in ['', 'file:///', 'não é endereço']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MealThumbnail(url: url, size: 72)),
        ),
      );
      expect(find.byKey(const Key('meal-photo-unavailable')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
