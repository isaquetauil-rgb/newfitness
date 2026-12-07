import 'package:newfitness/shared/models/workout.dart';

/// Comparação divertida do volume levantado com coisas do dia a dia
/// ("≈ 8 elefantes"). Pesos aproximados, só para dar noção do tamanho.
class VolumeComparison {
  const VolumeComparison(this.emoji, this.singular, this.plural, this.kg);

  final String emoji;
  final String singular;
  final String plural;

  /// Peso aproximado de UM.
  final double kg;

  static const all = [
    VolumeComparison('🐕', 'cachorro grande', 'cachorros grandes', 40),
    VolumeComparison('🏍️', 'moto', 'motos', 150),
    VolumeComparison('🎹', 'piano', 'pianos', 300),
    VolumeComparison('🚗', 'carro popular', 'carros populares', 1000),
    VolumeComparison('🦏', 'rinoceronte', 'rinocerontes', 2300),
    VolumeComparison('🐘', 'elefante', 'elefantes', 6000),
    VolumeComparison('🚌', 'ônibus', 'ônibus', 12000),
    VolumeComparison('✈️', 'avião comercial', 'aviões comerciais', 42000),
    VolumeComparison('🐋', 'baleia-azul', 'baleias-azuis', 150000),
  ];

  /// Carro popular (~1 t): unidade fixa do histórico, para os treinos
  /// darem para comparar entre si.
  static const car = VolumeComparison(
    '🚗',
    'carro popular',
    'carros populares',
    1000,
  );

  /// Comparação de UM treino: sempre em carros (a partir de meio carro);
  /// abaixo disso, o que couber.
  static VolumeComparison? forWorkout(double volumeKg) =>
      volumeKg >= car.kg / 2 ? car : pick(volumeKg);

  /// O maior item que cabe ao menos 2 vezes no volume (ou 1 vez, se nenhum
  /// cabe 2). `null` para volume muito pequeno.
  static VolumeComparison? pick(double volumeKg) {
    VolumeComparison? best;
    for (final c in all) {
      if (volumeKg >= c.kg * 2) best = c;
    }
    if (best != null) return best;
    for (final c in all) {
      if (volumeKg >= c.kg) best = c;
    }
    return best;
  }

  /// "≈ 8 elefantes", "≈ 1 ônibus", "≈ 2,5 aviões comerciais".
  String describe(double volumeKg) {
    final n = volumeKg / kg;
    final rounded = n >= 10 ? n.round().toDouble() : (n * 2).round() / 2;
    final text = rounded == rounded.roundToDouble()
        ? '${rounded.toInt()}'
        : rounded.toString().replaceAll('.', ',');
    return '≈ $text ${rounded == 1 ? singular : plural}';
  }
}

/// Peso de um saco de cimento — referência que todo mundo já carregou ou
/// viu carregar.
const double cementBagKg = 50;

/// "≈ 964 sacos de cimento de 50 kg" (ou `null` se não chega a 1 saco).
String? cementBags(double volumeKg) {
  final n = (volumeKg / cementBagKg).round();
  if (n < 1) return null;
  final text = n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return '≈ $text saco${n == 1 ? '' : 's'} de cimento de 50 kg';
}

/// Conta de um exercício para explicar o volume: "9 × 25 + 9 × 30 = 495".
class VolumeExample {
  const VolumeExample(this.exerciseName, this.terms, this.totalKg);

  final String exerciseName;

  /// Cada série como (reps, kg).
  final List<(int, double)> terms;
  final double totalKg;
}

/// O exercício de maior volume do treino, com a conta de cada série que
/// conta (aquecimento e série sem carga ficam de fora). `null` se nenhum.
VolumeExample? volumeExampleOf(Workout workout) {
  VolumeExample? best;
  for (final e in workout.exercises) {
    final terms = [
      for (final s in e.sets)
        if (s.countsForStats && s.reps > 0 && s.weightKg > 0)
          (s.reps, s.weightKg),
    ];
    if (terms.isEmpty) continue;
    final total = terms.fold<double>(0, (sum, t) => sum + t.$1 * t.$2);
    // Prefere um exercício com várias séries (a conta explica melhor).
    final better =
        best == null ||
        (terms.length >= 2 && best.terms.length < 2) ||
        ((terms.length >= 2) == (best.terms.length >= 2) &&
            total > best.totalKg);
    if (better) {
      best = VolumeExample(e.exerciseName, terms, total);
    }
  }
  return best;
}
