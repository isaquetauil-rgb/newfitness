/// Formatação de números para a tela, em pt-BR. Use SEMPRE estas funções para
/// mostrar peso: vírgula decimal e sem ".0" (19 kg, 13,3 kg, 62,5 kg).
library;

/// Número de quilos em pt-BR, sem a unidade: até 2 casas, sem zeros à
/// direita e com ponto de milhar. 19 → "19", 13.3 → "13,3", 1.25 → "1,25",
/// 1100 → "1.100", 52340.5 → "52.340,5".
///
/// Só para MOSTRAR. Em campo editável use o número sem milhar (o "." seria
/// lido como vírgula decimal).
String formatKgNumber(double kg) {
  final rounded = (kg * 100).round() / 100;
  var text = rounded.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  if (text == '-0') text = '0';
  final negative = text.startsWith('-');
  if (negative) text = text.substring(1);
  final parts = text.split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final decimals = parts.length > 1 ? ',${parts[1]}' : '';
  return '${negative ? '-' : ''}$grouped$decimals';
}

/// Peso com a unidade: "19 kg", "13,3 kg", "62,5 kg", "52.340 kg".
String formatKg(double kg) => '${formatKgNumber(kg)} kg';

/// Distância: "800 m", "1,2 km", "10 km".
String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  final km = (meters / 100).round() / 10;
  return '${formatKgNumber(km)} km';
}

/// RPE: "RPE 8", "RPE 7,5".
String formatRpe(double rpe) => 'RPE ${formatKgNumber(rpe)}';

/// Segundos de exercício por tempo: "45 s", "1 min 30 s".
String formatSeconds(int seconds) {
  if (seconds < 60) return '$seconds s';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '$m min' : '$m min $s s';
}

/// Peso grande de um jeito curto: "850 kg", "8.190 kg", "48,2 mil kg",
/// "1,25 mi kg". Para totais (volume); carga de série continua [formatKg].
String formatKgCompact(double kg) {
  final abs = kg.abs();
  if (abs < 10000) return formatKg(kg.roundToDouble());
  if (abs < 1000000) {
    return '${formatKgNumber((kg / 100).round() / 10)} mil kg';
  }
  return '${formatKgNumber((kg / 10000).round() / 100)} mi kg';
}

/// Rótulo curto de eixo: "800", "8 mil", "12,5 mil", "1,2 mi".
String formatAxisKg(double kg) {
  final abs = kg.abs();
  if (abs < 1000) return formatKgNumber(kg.roundToDouble());
  if (abs < 1000000) return '${formatKgNumber((kg / 100).round() / 10)} mil';
  return '${formatKgNumber((kg / 100000).round() / 10)} mi';
}

/// "1 treino", "2 treinos": número com a palavra no singular ou plural, em
/// vez de "treino(s)".
String countOf(int n, String one, String many) => '$n ${n == 1 ? one : many}';
