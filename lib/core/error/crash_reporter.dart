import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// Manda para o Firebase Crashlytics os erros graves (nível SEVERE ou maior)
/// que já passam pelo [AppLogger] — incluindo os que o [ErrorHandler] e o
/// `runZonedGuarded` de `main()` capturam. Assim dá para saber quando o app
/// quebra no celular de alguém, com o motivo.
///
/// Só liga no app de verdade: em debug (emulador, `flutter run`, Firebase
/// local) e na web fica desligado, para não misturar testes com usuários.
class CrashReporter {
  CrashReporter._();

  static bool get _enabled => !kDebugMode && !kIsWeb;

  static Future<void> init() async {
    if (kIsWeb) return;
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(_enabled);
    if (!_enabled) return;

    Logger.root.onRecord
        .where((r) => r.level >= Level.SEVERE)
        .listen((r) => report(crashlytics, r));

    // Só o código da conta (sem nome nem e-mail), para juntar os erros de
    // uma mesma pessoa.
    FirebaseAuth.instance.authStateChanges().listen(
      (user) => crashlytics.setUserIdentifier(user?.uid ?? ''),
    );
  }

  @visibleForTesting
  static Future<void> report(FirebaseCrashlytics crashlytics, LogRecord r) {
    return crashlytics.recordError(
      r.error ?? r.message,
      r.stackTrace,
      reason: '${r.loggerName}: ${r.message}',
    );
  }
}
