import 'package:newfitness/shared/models/workout.dart';

/// Um ponto da linha: o dia do treino e o volume dele.
class VolumePoint {
  const VolumePoint(this.date, this.volumeKg);

  final DateTime date;
  final double volumeKg;
}

/// Uma linha do gráfico: todas as vezes que o aluno fez o MESMO treino
/// (ex.: "Segunda - Costas e bíceps"), em ordem de data.
class VolumeSeries {
  const VolumeSeries({
    required this.key,
    required this.label,
    required this.fullName,
    required this.points,
  });

  /// Identifica o treino (nome do treino do plano, ou o nome do treino).
  final String key;

  /// Nome curto para a legenda ("Segunda").
  final String label;

  /// Nome completo ("Segunda - Costas e bíceps").
  final String fullName;

  final List<VolumePoint> points;

  /// Quanto a última vez mudou em relação à anterior (0,62 = +62%), ou
  /// `null` se só tem uma vez (ou a anterior foi 0).
  double? get lastChange {
    if (points.length < 2) return null;
    final before = points[points.length - 2].volumeKg;
    if (before <= 0) return null;
    return points.last.volumeKg / before - 1;
  }
}

/// Qual "treino" é este: o nome do treino do plano (Segunda, Treino A...)
/// ou, no treino livre, o nome que o aluno deu.
String workoutSeriesKey(Workout w) {
  final label = w.source?.subWorkoutLabel.trim() ?? '';
  if (label.isNotEmpty) return label;
  final name = w.name.trim();
  // "Plano · Treino A" → "Treino A".
  final dot = name.lastIndexOf(' · ');
  return dot >= 0 ? name.substring(dot + 3).trim() : name;
}

/// "Segunda - Costas e bíceps" → "Segunda"; sem separador, o nome todo.
String shortSeriesLabel(String fullName) {
  for (final sep in [' - ', ' – ', ' — ', ': ']) {
    final i = fullName.indexOf(sep);
    if (i > 0) return fullName.substring(0, i).trim();
  }
  return fullName;
}

/// Separa os treinos em linhas, uma por treino, na ordem em que cada um
/// apareceu pela primeira vez. Se dois treinos diferentes ficariam com o
/// mesmo nome curto, a legenda usa o nome completo.
List<VolumeSeries> volumeSeriesByWorkout(List<Workout> workouts) {
  final sorted = [...workouts]..sort((a, b) => a.date.compareTo(b.date));
  final groups = <String, List<VolumePoint>>{};
  for (final w in sorted) {
    groups
        .putIfAbsent(workoutSeriesKey(w), () => [])
        .add(VolumePoint(w.date, w.totalVolume));
  }
  final shortCount = <String, int>{};
  for (final key in groups.keys) {
    final s = shortSeriesLabel(key);
    shortCount[s] = (shortCount[s] ?? 0) + 1;
  }
  return [
    for (final e in groups.entries)
      VolumeSeries(
        key: e.key,
        label: shortCount[shortSeriesLabel(e.key)] == 1
            ? shortSeriesLabel(e.key)
            : e.key,
        fullName: e.key,
        points: e.value,
      ),
  ];
}

/// Escala do eixo do volume: começa em 0 e sobe em degraus redondos
/// (1, 2, 2,5 ou 5 × 10^n), com folga acima do maior treino.
class AxisScale {
  const AxisScale(this.max, this.interval);

  final double max;
  final double interval;

  factory AxisScale.forMax(double highest) {
    if (highest <= 0) return const AxisScale(1000, 250);
    final raw = highest / 4;
    var magnitude = 1.0;
    while (magnitude * 10 <= raw) {
      magnitude *= 10;
    }
    final interval = [
      1.0,
      2.0,
      2.5,
      5.0,
      10.0,
    ].map((f) => f * magnitude).firstWhere((step) => step >= raw);
    final steps = (highest / interval).ceil();
    return AxisScale(
      interval * (steps + (highest % interval == 0 ? 1 : 0)),
      interval,
    );
  }
}
