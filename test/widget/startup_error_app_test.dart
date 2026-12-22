import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/app/startup_error_app.dart';

void main() {
  testWidgets('falha ao abrir: explica e tenta de novo', (tester) async {
    var tries = 0;
    await tester.pumpWidget(StartupErrorApp(onRetry: () async => tries++));
    expect(find.text('Não foi possível abrir o NewFitness'), findsOneWidget);
    await tester.tap(find.byKey(const Key('startup-retry')));
    await tester.pumpAndSettle();
    expect(tries, 1);
    expect(find.text('Tentar de novo'), findsOneWidget);
  });
}
