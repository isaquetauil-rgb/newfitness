import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/agenda/logic/appointment_provider.dart';
import 'package:newfitness/features/agenda/presentation/agenda_screen.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/shared/models/appointment.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

import '../helpers/mocks.dart';

class _MockAuth extends Mock implements AuthProvider {}

class _MockAppointments extends Mock implements AppointmentProvider {}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('o app é aberto sempre em português', () {
    final app = File('lib/app/app.dart').readAsStringSync();
    expect(app, contains("locale: const Locale('pt', 'BR')"));
    expect(app, contains('GlobalMaterialLocalizations.delegates'));
  });

  testWidgets('agendar: calendário e relógio em português', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);

    final user = MockUser();
    when(() => user.uid).thenReturn('i1');
    final auth = _MockAuth();
    when(() => auth.user).thenReturn(user);
    when(() => auth.profile).thenReturn(
      const UserProfile(
        uid: 'i1',
        name: 'Personal',
        email: 'p@p.com',
        role: UserRole.instructor,
      ),
    );
    final appointments = _MockAppointments();
    when(() => appointments.watchForInstructor('i1'))
        .thenAnswer((_) => Stream.value(<Appointment>[]));
    final firestore = MockFirestoreService();
    when(() => firestore.watchStudents('i1')).thenAnswer(
      (_) => Stream.value([
        {'uid': 'u1', 'name': 'Ana'},
      ]),
    );
    getIt.registerSingleton<FirestoreService>(firestore);
    addTearDown(() => getIt.unregister<FirestoreService>());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AppointmentProvider>.value(
            value: appointments,
          ),
        ],
        child: const MaterialApp(
          locale: Locale('pt', 'BR'),
          supportedLocales: [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: AgendaScreen(),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await settle();
    // Volta 2 meses e toca no dia 10: antes o calendário quebrava.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    await tester.tap(find.text('10'));
    await tester.pump();
    await tester.tap(find.text('Novo agendamento'));
    await settle();

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle();
    await tester.tap(find.text('Ana').last);
    await settle();
    expect(find.text('Ana'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await settle();
    expect(find.text('Selecione a data'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await settle();

    await tester.tap(find.byIcon(Icons.schedule_outlined));
    await settle();
    expect(find.text('Selecione o horário'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
