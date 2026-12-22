enum MealType { breakfast, lunch, dinner, snack }

extension MealTypeLabel on MealType {
  String get label {
    switch (this) {
      case MealType.breakfast:
        return 'Café da manhã';
      case MealType.lunch:
        return 'Almoço';
      case MealType.dinner:
        return 'Janta';
      case MealType.snack:
        return 'Lanche';
    }
  }
}

class MealPhoto {
  final String id;
  final String userId;
  final DateTime date;
  final MealType mealType;

  /// Caminho no Storage (`users/{uid}/meal_photos/...`). Fotos novas só
  /// têm isto: a leitura passa pelas regras a cada acesso (sem link com
  /// token que vale para sempre).
  final String? storagePath;

  /// URL de download antiga (com token). Só em fotos de antes da mudança.
  final String imageUrl;
  final String? aiAnalysis;

  /// Motivo de a análise da IA não ter saído (ex: limite do plano). Sem
  /// isso o card ficava em "Analisando com IA..." para sempre.
  final String? aiAnalysisError;

  const MealPhoto({
    required this.id,
    required this.userId,
    required this.date,
    required this.mealType,
    this.imageUrl = '',
    this.storagePath,
    this.aiAnalysis,
    this.aiAnalysisError,
  });

  factory MealPhoto.fromMap(String id, Map<String, dynamic> map) {
    return MealPhoto(
      id: id,
      userId: map['userId'] as String? ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(
        map['date'] as int? ?? DateTime.now().millisecondsSinceEpoch,
      ),
      mealType: MealType.values.firstWhere(
        (t) => t.name == map['mealType'],
        orElse: () => MealType.snack,
      ),
      imageUrl: map['imageUrl'] as String? ?? '',
      storagePath: (map['storagePath'] as String?)?.trim().isEmpty ?? true
          ? null
          : map['storagePath'] as String,
      aiAnalysis: map['aiAnalysis'] as String?,
      aiAnalysisError: map['aiAnalysisError'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'date': date.millisecondsSinceEpoch,
      'mealType': mealType.name,
      if (storagePath != null) 'storagePath': storagePath,
      if (storagePath == null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
      'aiAnalysis': aiAnalysis,
      'aiAnalysisError': aiAnalysisError,
    };
  }
}
