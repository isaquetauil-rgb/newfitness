import 'dart:typed_data';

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

  // PNG 1x1 transparente.
  final png = Uint8List.fromList([
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0x00,
    0x01,
    0x00,
    0x00,
    0x05,
    0x00,
    0x01,
    0x0D,
    0x0A,
    0x2D,
    0xB4,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]);

  testWidgets('foto nova é baixada pelo caminho, sem link', (tester) async {
    MealThumbnail.clearCache();
    final asked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MealThumbnail(
            storagePath: 'users/u/meal_photos/1.jpg',
            size: 72,
            loader: (path) async {
              asked.add(path);
              return png;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, ['users/u/meal_photos/1.jpg']);
    expect(find.byKey(const Key('meal-photo-private')), findsOneWidget);
  });

  testWidgets('sem permissão (nutri desvinculada) vira quadro', (tester) async {
    MealThumbnail.clearCache();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MealThumbnail(
            storagePath: 'users/u/meal_photos/2.jpg',
            size: 72,
            loader: (_) async => throw Exception('unauthorized'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meal-photo-unavailable')), findsOneWidget);
  });
}
