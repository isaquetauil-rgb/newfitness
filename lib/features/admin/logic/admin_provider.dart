import 'package:flutter/foundation.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/network/functions_client.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

/// Números gerais do app, mostrados no painel de administração.
class AdminStats {
  const AdminStats({
    required this.totalUsers,
    required this.totalStudents,
    required this.totalInstructors,
    required this.totalNutritionists,
    required this.totalExercises,
    required this.totalWorkoutsLogged,
    required this.activeSubscriptions,
    this.fromServer = true,
  });

  final int totalUsers;
  final int totalStudents;
  final int totalInstructors;
  final int totalNutritionists;
  final int totalExercises;

  /// `null` quando só o servidor sabe contar (ver [fromServer]).
  final int? totalWorkoutsLogged;
  final int? activeSubscriptions;

  /// `false` = a Cloud Function não respondeu (ex.: ainda não publicada) e
  /// os números vieram de uma contagem feita no próprio app, com o que o
  /// admin pode ler: usuários por papel e exercícios. Treinos e assinaturas
  /// de todos os alunos só o servidor conta.
  final bool fromServer;
}

/// Lógica do painel de administração — gerenciar usuários (promover/
/// rebaixar papel) e a biblioteca de exercícios compartilhada. Só o dono
/// do app acessa isto (ver [AuthProvider.isAdmin]); as regras do
/// Firestore são a barreira de segurança real.
class AdminProvider extends ChangeNotifier {
  AdminProvider({
    FirestoreService? firestoreService,
    FunctionsClient? functionsClient,
  }) : _firestoreService = firestoreService ?? getIt<FirestoreService>(),
       _functionsClientOverride = functionsClient;

  final FirestoreService _firestoreService;

  // Criado só quando o painel pede as estatísticas (mesmo motivo de
  // `AuthProvider`: `FunctionsClient()` exige o Firebase inicializado).
  final FunctionsClient? _functionsClientOverride;
  FunctionsClient? _lazyFunctionsClient;
  FunctionsClient get _functionsClient =>
      _functionsClientOverride ?? (_lazyFunctionsClient ??= FunctionsClient());

  Stream<List<UserProfile>> watchAllUsers() {
    return _firestoreService.watchAllUsers();
  }

  /// Promove um usuário a instrutor. O código de convite é emitido pela
  /// Cloud Function `ensureInviteCode` quando a pessoa abrir o app.
  Future<void> promoteToInstructor(UserProfile user) =>
      setRole(user, UserRole.instructor);

  /// Promove um usuário a nutricionista (papel isolado — ver
  /// `firestore.rules`).
  Future<void> promoteToNutritionist(UserProfile user) =>
      setRole(user, UserRole.nutritionist);

  /// Muda o papel pela Cloud Function `setUserRole` — o único caminho: as
  /// regras não deixam o cliente (nem o admin) gravar `role`. Ao tirar
  /// alguém de instrutor, a Function encerra antes todos os vínculos de
  /// instrutor dele (senão ele continuaria acessando os alunos antigos).
  /// Devolve quantos alunos foram desvinculados; lança o erro da Function
  /// se falhar (nesse caso o papel NÃO mudou).
  Future<int> setRole(UserProfile user, UserRole role) async {
    final result = await _functionsClient.call('setUserRole', {
      'uid': user.uid,
      'role': userRoleToString(role),
    });
    return (result['revokedStudents'] as num?)?.toInt() ?? 0;
  }

  /// Rebaixa um instrutor/nutricionista a aluno. De instrutor, os vínculos
  /// com os alunos são encerrados pela Function (histórico preservado).
  Future<void> demoteToStudent(UserProfile user) =>
      setRole(user, UserRole.student);

  Future<void> saveExercise(Exercise exercise) {
    return _firestoreService.seedExercise(exercise);
  }

  Future<void> deleteExercise(String id) {
    // "Apagar" = ARQUIVAR (o histórico continua achando o exercício).
    return _firestoreService.archiveExercise(id);
  }

  /// Estatísticas do painel, calculadas no servidor pela Cloud Function
  /// `getAdminStats` (só responde ao admin). Antes o app contava direto no
  /// Firestore, e as contagens de treinos/assinaturas de todos os alunos
  /// eram negadas pelas regras — o painel ficava carregando para sempre.
  /// Com [timeout] o painel nunca fica esperando indefinidamente.
  ///
  /// Se a função falhar (ex.: ainda não publicada), conta no próprio app o
  /// que o admin pode ler — usuários por papel e exercícios — e devolve com
  /// [AdminStats.fromServer] `false`. Só dá erro se isso também falhar.
  Future<AdminStats> loadStats({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final Map<String, dynamic> data;
    try {
      data = await _functionsClient.call('getAdminStats', {}).timeout(timeout);
    } catch (error, stack) {
      try {
        return await _countInApp().timeout(timeout);
      } catch (_) {
        Error.throwWithStackTrace(error, stack);
      }
    }
    int read(String key) => (data[key] as num?)?.toInt() ?? 0;
    return AdminStats(
      totalUsers: read('totalUsers'),
      totalStudents: read('totalStudents'),
      totalInstructors: read('totalInstructors'),
      totalNutritionists: read('totalNutritionists'),
      totalExercises: read('totalExercises'),
      totalWorkoutsLogged: read('totalWorkoutsLogged'),
      activeSubscriptions: read('activeSubscriptions'),
    );
  }

  Future<AdminStats> _countInApp() async {
    final users = await _firestoreService.getAllUsers();
    final exercises = await _firestoreService.watchExercises().first;
    int count(UserRole role) => users.where((u) => u.role == role).length;
    return AdminStats(
      totalUsers: users.length,
      totalStudents: count(UserRole.student),
      totalInstructors: count(UserRole.instructor),
      totalNutritionists: count(UserRole.nutritionist),
      totalExercises: exercises.where((e) => !e.archived).length,
      totalWorkoutsLogged: null,
      activeSubscriptions: null,
      fromServer: false,
    );
  }
}
