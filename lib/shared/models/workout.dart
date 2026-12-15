import 'logged_exercise.dart';
import 'rest_adjustment.dart';

/// De qual plano/sub-treino um treino foi iniciado (ver
/// `WorkoutProvider.startFromPlan`). Cópia dos dados no momento do início —
/// o histórico continua mostrando a origem mesmo se o plano for renomeado
/// ou apagado depois. Ausente em treino livre e em treinos antigos.
class WorkoutSource {
  final String planId;
  final String planTitle;
  final String subWorkoutLabel;

  /// Exercícios na ordem do professor quando o treino começou, para o
  /// "Voltar à ordem do professor". Campo opcional.
  final List<String>? planOrder;

  const WorkoutSource({
    required this.planId,
    required this.planTitle,
    required this.subWorkoutLabel,
    this.planOrder,
  });

  factory WorkoutSource.fromMap(Map<String, dynamic> map) {
    return WorkoutSource(
      planId: map['planId'] as String? ?? '',
      planTitle: map['planTitle'] as String? ?? '',
      subWorkoutLabel: map['subWorkoutLabel'] as String? ?? '',
      planOrder: (map['planOrder'] as List<dynamic>?)
          ?.whereType<String>()
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'planId': planId,
      'planTitle': planTitle,
      'subWorkoutLabel': subWorkoutLabel,
      'planOrder': ?planOrder,
    };
  }
}

/// Um treino completo: uma sessão feita em uma data, com vários exercícios.
/// Comentário do personal sobre um treino do aluno (ex.: "Boa! Na próxima
/// sobe 2 kg no supino"). Só o personal vinculado escreve; o aluno lê no
/// histórico.
class CoachComment {
  const CoachComment({
    required this.text,
    required this.authorName,
    required this.at,
  });

  /// Limite de tamanho do texto (o mesmo das regras do Firestore).
  static const maxLength = 500;

  final String text;
  final String authorName;
  final DateTime at;

  static CoachComment? fromMapOrNull(Object? raw) {
    if (raw is! Map) return null;
    final text = (raw['text'] as String? ?? '').trim();
    if (text.isEmpty) return null;
    return CoachComment(
      text: text,
      authorName: raw['authorName'] as String? ?? 'Personal',
      at: DateTime.fromMillisecondsSinceEpoch(
        (raw['at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toMap() => {
    'text': text,
    'authorName': authorName,
    'at': at.millisecondsSinceEpoch,
  };
}

class Workout {
  final String id;
  final String userId;
  final DateTime date;
  final String name;
  final List<LoggedExercise> exercises;
  final int durationSeconds;

  /// Origem do treino quando iniciado a partir de um plano; `null` em
  /// treino livre.
  final WorkoutSource? source;

  /// Origem quando o treino veio de outro app: `'hevy'` ou `'strong'`.
  /// `null` = registrado no NewFitness. Campo opcional.
  final String? importedFrom;

  /// Identidade do treino no arquivo importado (app + início + nome): evita
  /// duplicar ao importar o mesmo arquivo de novo. Campo opcional.
  final String? importKey;

  /// Anotação do treino (ex.: descrição vinda do Hevy/Strong). Opcional.
  final String? notes;

  /// Comentário do personal (opcional). Vai no [toMap] para o aluno não
  /// apagar o comentário ao regravar o próprio treino.
  final CoachComment? coachComment;

  /// Descansos que o aluno aumentou, diminuiu ou pulou (um por exercício).
  /// Campo opcional.
  final List<RestAdjustment> restAdjustments;

  bool get isImported => importedFrom != null;

  /// "Importado do Hevy" / "Importado do Strong"; `null` se não importado.
  String? get importLabel => switch (importedFrom) {
    null => null,
    'hevy' => 'Importado do Hevy',
    'strong' => 'Importado do Strong',
    _ => 'Importado',
  };

  Workout({
    required this.id,
    required this.userId,
    required this.date,
    this.name = 'Treino',
    List<LoggedExercise>? exercises,
    this.durationSeconds = 0,
    this.source,
    this.importedFrom,
    this.importKey,
    this.notes,
    this.coachComment,
    List<RestAdjustment>? restAdjustments,
  }) : exercises = exercises ?? [],
       restAdjustments = restAdjustments ?? [];

  /// Cópia com outro [name] — o resto do treino é o mesmo.
  Workout copyWith({String? name}) => Workout(
    id: id,
    userId: userId,
    date: date,
    name: name ?? this.name,
    exercises: exercises,
    durationSeconds: durationSeconds,
    source: source,
    importedFrom: importedFrom,
    importKey: importKey,
    notes: notes,
    coachComment: coachComment,
    restAdjustments: restAdjustments,
  );

  /// Volume total do treino (soma de reps * peso de todas as séries).
  double get totalVolume => exercises.fold(0, (sum, e) => sum + e.totalVolume);

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets.length);

  factory Workout.fromMap(String id, Map<String, dynamic> map) {
    final rawSource = map['source'];
    return Workout(
      id: id,
      userId: map['userId'] as String? ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(
        map['date'] as int? ?? DateTime.now().millisecondsSinceEpoch,
      ),
      name: map['name'] as String? ?? 'Treino',
      exercises:
          (map['exercises'] as List<dynamic>?)
              ?.map(
                (e) =>
                    LoggedExercise.fromMap(Map<String, dynamic>.from(e as Map)),
              )
              .toList() ??
          [],
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      source: rawSource is Map
          ? WorkoutSource.fromMap(Map<String, dynamic>.from(rawSource))
          : null,
      importedFrom: map['importedFrom'] as String?,
      importKey: map['importKey'] as String?,
      notes: map['notes'] as String?,
      coachComment: CoachComment.fromMapOrNull(map['coachComment']),
      restAdjustments: [
        if (map['restAdjustments'] is List)
          for (final raw in map['restAdjustments'] as List)
            ?RestAdjustment.fromMap(raw),
      ],
    );
  }

  /// `source` é omitido quando nulo (treino livre/antigo).
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'date': date.millisecondsSinceEpoch,
      'name': name,
      'exercises': exercises.map((e) => e.toMap()).toList(),
      'durationSeconds': durationSeconds,
      'source': ?source?.toMap(),
      'importedFrom': ?importedFrom,
      'importKey': ?importKey,
      if (notes != null && notes!.trim().isNotEmpty) 'notes': notes,
      'coachComment': ?coachComment?.toMap(),
      if (restAdjustments.isNotEmpty)
        'restAdjustments': restAdjustments.map((r) => r.toMap()).toList(),
    };
  }
}
