import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/workout/presentation/coach_sees_notice.dart';

Widget _app() => const MaterialApp(home: Scaffold(body: CoachSeesNotice()));

void main() {
  tearDown(() {
    if (getIt.isRegistered<LocalPrefs>()) getIt.unregister<LocalPrefs>();
  });

  Future<LocalPrefs> register(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    final prefs = LocalPrefs(await SharedPreferences.getInstance());
    getIt.registerSingleton<LocalPrefs>(prefs);
    return prefs;
  }

  testWidgets('aparece uma vez e some em "Entendi"', (tester) async {
    final prefs = await register({});
    await tester.pumpWidget(_app());
    expect(find.byKey(const ValueKey('coach-sees-notice')), findsOneWidget);
    expect(
      find.textContaining('seu personal vê o que você mudou'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('coach-sees-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('coach-sees-notice')), findsNothing);
    expect(prefs.coachSeesNoticeShown, isTrue);
  });

  testWidgets('não aparece de novo depois de visto', (tester) async {
    await register({'coach_sees_notice_shown': true});
    await tester.pumpWidget(_app());
    expect(find.byKey(const ValueKey('coach-sees-notice')), findsNothing);
  });
}
