import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app.dart';
import 'app/startup_error_app.dart';
import 'core/di/injector.dart';
import 'core/error/crash_reporter.dart';
import 'core/error/error_handler.dart';
import 'core/firebase/local_emulators.dart';
import 'core/logging/app_logger.dart';
import 'features/body_map/data/muscle_map_license.dart';
import 'firebase_options.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      AppLogger.init();
      ErrorHandler.init();
      registerMuscleMapLicense();

      await _boot();
    },
    (error, stack) {
      AppLogger.of('main')
          .severe('Erro não tratado fora do ciclo do Flutter', error, stack);
    },
  );
}

bool _firebaseReady = false;
bool _injectorReady = false;

/// Prepara o Firebase e os serviços e abre o app. Se algo falhar, mostra
/// uma tela com "Tentar de novo" em vez de deixar a tela branca. Cada etapa
/// feita não se repete na nova tentativa.
Future<void> _boot() async {
  try {
    if (!_firebaseReady) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (useLocalFirebase) await connectToLocalFirebase();
      _firebaseReady = true;
      // Relatório de erros não pode impedir o app de abrir.
      try {
        await CrashReporter.init();
      } catch (e, st) {
        AppLogger.of('main').warning('Crashlytics não iniciou', e, st);
      }
    }
    await initializeDateFormatting('pt_BR');

    if (!_injectorReady) {
      setupInjector();
      _injectorReady = true;
    }
    await getIt.allReady();

    // A barra de navegação do Android fica escondida pelo lado nativo
    // (MainActivity.kt), que funciona em todos os celulares.

    runApp(const NewFitnessApp());
  } catch (e, st) {
    AppLogger.of('main').severe('O app não conseguiu abrir', e, st);
    runApp(StartupErrorApp(onRetry: _boot));
  }
}
