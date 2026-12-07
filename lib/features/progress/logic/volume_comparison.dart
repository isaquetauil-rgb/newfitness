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
