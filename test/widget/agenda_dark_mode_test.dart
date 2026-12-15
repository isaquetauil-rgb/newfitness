import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/agenda/logic/appointment_provider.dart';
import 'package:newfitness/features/agenda/presentation/agenda_screen.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/shared/models/appointment.dart';
import 'package:newfitness/shared/models/user_profile.dart';

import '../helpers/mocks.dart';

class _MockAuth extends Mock implements AuthProvider {}

class _MockAppointments extends Mock implements AppointmentProvider {}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  for (final brightness in Brightness.values) {
    testWidgets('dias do calendário são legíveis no modo ${brightness.name}', (
      tester,
    ) async {
      final user = MockUser();
      when(() => user.uid).thenReturn('u1');
      final auth = _MockAuth();
      when(() => auth.user).thenReturn(user);
      when(
        () => auth.profile,
      ).thenReturn(const UserProfile(uid: 'u1', name: 'Ana', email: 'a@a.com'));
      final appointments = _MockAppointments();
      when(() => appointments.watchForStudent('u1'))
          .thenAnswer((_) => Stream.value(<Appointment>[]));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<AppointmentProvider>.value(
              value: appointments,
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const AgendaScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      // Um dia que não é hoje (hoje fica selecionado, com texto branco).
      final day = DateTime.now().day == 20 ? '21' : '20';
      final color = tester.widget<Text>(find.text(day)).style!.color!;
      final light = color.computeLuminance() > 0.5;
      expect(light, brightness == Brightness.dark);
    });
  }
}
