import 'package:shared_preferences/shared_preferences.dart';

/// Persistência local leve para preferências de UI — não é fonte de verdade
/// de dados do usuário (isso continua no Firestore). Usado para lembrar,
/// por exemplo, a última aba aberta no app.
class LocalPrefs {
  LocalPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _lastTabIndexKey = 'last_tab_index';
  static const _darkModeKey = 'dark_mode';
  static const _themeModeKey = 'theme_mode';
  static const _activeWorkoutKey = 'active_workout_v1';
  static const _onboardingSeenKey = 'onboarding_seen';

  int? get lastTabIndex => _prefs.getInt(_lastTabIndexKey);

  Future<void> setLastTabIndex(int index) =>
      _prefs.setInt(_lastTabIndexKey, index);

  /// As telas de primeira visita já foram vistas neste aparelho?
  bool get onboardingSeen => _prefs.getBool(_onboardingSeenKey) ?? false;

  Future<void> setOnboardingSeen() => _prefs.setBool(_onboardingSeenKey, true);

  bool get isDarkMode => _prefs.getBool(_darkModeKey) ?? false;

  Future<void> setDarkMode(bool value) => _prefs.setBool(_darkModeKey, value);

  /// Tema escolhido: 'light', 'dark' ou 'system'. Quem nunca escolheu segue
  /// a chave antiga (liga/desliga) e, sem ela, fica no claro (como sempre foi).
  String get themeMode {
    final saved = _prefs.getString(_themeModeKey);
    if (saved != null) return saved;
    final legacy = _prefs.getBool(_darkModeKey);
    if (legacy == null) return 'light';
    return legacy ? 'dark' : 'light';
  }

  Future<void> setThemeMode(String value) =>
      _prefs.setString(_themeModeKey, value);

  /// Rascunho do treino em andamento (JSON) — ver `ActiveWorkoutStore`.
  String? get activeWorkoutJson => _prefs.getString(_activeWorkoutKey);

  Future<void> setActiveWorkoutJson(String json) =>
      _prefs.setString(_activeWorkoutKey, json);

  Future<void> clearActiveWorkout() => _prefs.remove(_activeWorkoutKey);

  /// O PAR-Q já abriu sozinho neste aparelho (o onboarding não insiste;
  /// depois disso, só o cartão da tela inicial lembra).
  static const _restNoticeAskedKey = 'rest_notice_asked';

  /// Já explicou e pediu a permissão dos avisos de descanso (uma vez só).
  bool get restNoticeAsked => _prefs.getBool(_restNoticeAskedKey) ?? false;
  Future<void> setRestNoticeAsked() =>
      _prefs.setBool(_restNoticeAskedKey, true);

  static const _coachSeesNoticeKey = 'coach_sees_notice_shown';

  /// Já avisou o aluno de que o personal vê o que ele muda no treino.
  bool get coachSeesNoticeShown => _prefs.getBool(_coachSeesNoticeKey) ?? false;
  Future<void> setCoachSeesNoticeShown() =>
      _prefs.setBool(_coachSeesNoticeKey, true);

  static const _parqPromptedKey = 'parq_prompted';
  bool get parqPrompted => _prefs.getBool(_parqPromptedKey) ?? false;
  Future<void> setParqPrompted() => _prefs.setBool(_parqPromptedKey, true);

  // Cronômetro de descanso (Configurações). Tudo ligado por padrão.
  static const _restAutoStartKey = 'rest_auto_start';
  static const _restSoundKey = 'rest_sound';
  static const _restVibrationKey = 'rest_vibration';

  bool get restAutoStart => _prefs.getBool(_restAutoStartKey) ?? true;
  bool get restSound => _prefs.getBool(_restSoundKey) ?? true;
  bool get restVibration => _prefs.getBool(_restVibrationKey) ?? true;

  Future<void> setRestAutoStart(bool v) => _prefs.setBool(_restAutoStartKey, v);
  Future<void> setRestSound(bool v) => _prefs.setBool(_restSoundKey, v);
  Future<void> setRestVibration(bool v) => _prefs.setBool(_restVibrationKey, v);

  /// Mapa muscular com o desenho feminino (padrão: masculino).
  static const _bodyMapFemaleKey = 'body_map_female';
  bool get bodyMapFemale => _prefs.getBool(_bodyMapFemaleKey) ?? false;
  Future<void> setBodyMapFemale(bool v) => _prefs.setBool(_bodyMapFemaleKey, v);

  /// Integração com Health Connect / Apple Saúde neste aparelho. Desligada
  /// por padrão.
  static const _healthSyncKey = 'health_sync_enabled';
  bool get healthSyncEnabled => _prefs.getBool(_healthSyncKey) ?? false;
  Future<void> setHealthSyncEnabled(bool v) =>
      _prefs.setBool(_healthSyncKey, v);

  /// @ da academia do aluno no Instagram, sem o "@" (foto pós-treino).
  static const _gymInstagramKey = 'gym_instagram';
  String get gymInstagram => _prefs.getString(_gymInstagramKey) ?? '';
  Future<void> setGymInstagram(String v) =>
      _prefs.setString(_gymInstagramKey, v);

  /// Lembrete "volta a treinar" depois de alguns dias parado. Ligado por
  /// padrão.
  static const _comeBackKey = 'come_back_reminder';
  bool get comeBackReminder => _prefs.getBool(_comeBackKey) ?? true;
  Future<void> setComeBackReminder(bool v) => _prefs.setBool(_comeBackKey, v);
}
