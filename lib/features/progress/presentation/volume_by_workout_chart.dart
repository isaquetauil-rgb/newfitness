import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:newfitness/features/progress/logic/volume_series.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/utils/format.dart';

/// Cores das linhas (legíveis no tema claro e no escuro).
const _palette = [
  Color(0xFF4FC3F7),
  Color(0xFFFFB74D),
  Color(0xFF81C784),
  Color(0xFFE57373),
  Color(0xFFBA68C8),
  Color(0xFFFFD54F),
  Color(0xFF4DB6AC),
  Color(0xFFF06292),
];

/// Volume por treino com UMA linha para cada treino (Segunda, Terça...):
/// assim a Segunda é comparada com a Segunda, e não com o dia de perna.
/// Os botões da legenda ligam e desligam cada linha e mostram quanto a
/// última vez mudou em relação à anterior.
class VolumeByWorkoutChart extends StatefulWidget {
  const VolumeByWorkoutChart({super.key, required this.workouts});

  final List<Workout> workouts;

  @override
  State<VolumeByWorkoutChart> createState() => _VolumeByWorkoutChartState();
}

class _VolumeByWorkoutChartState extends State<VolumeByWorkoutChart> {
  final _hidden = <String>{};

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  void _toggle(String key, int visibleCount) {
    setState(() {
      if (_hidden.contains(key)) {
        _hidden.remove(key);
      } else if (visibleCount > 1) {
        // Sempre fica ao menos uma linha.
        _hidden.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final series = volumeSeriesByWorkout(widget.workouts);
    if (series.isEmpty) return const SizedBox.shrink();
    final colors = {
      for (var i = 0; i < series.length; i++)
        series[i].key: _palette[i % _palette.length],
    };
    _hidden.removeWhere((k) => !colors.containsKey(k));
    final visible = [
      for (final s in series)
        if (!_hidden.contains(s.key)) s,
    ];

    final first = _day(
      series
          .expand((s) => s.points)
          .map((p) => p.date)
          .reduce((a, b) => a.isBefore(b) ? a : b),
    );
    double x(DateTime d) => _day(d).difference(first).inDays.toDouble();
    final lastX = series
        .expand((s) => s.points)
        .map((p) => x(p.date))
        .reduce((a, b) => a > b ? a : b);
    final highest = visible
        .expand((s) => s.points)
        .fold<double>(0, (m, p) => p.volumeKg > m ? p.volumeKg : m);
    final scale = AxisScale.forMax(highest);
    // Umas 5 datas no eixo de baixo, sem encavalar.
    final dateInterval = lastX <= 4 ? 1.0 : (lastX / 4).ceilToDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (series.length > 1) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in series)
                _LegendChip(
                  key: ValueKey('volume-series-${s.key}'),
                  series: s,
                  color: colors[s.key]!,
                  selected: !_hidden.contains(s.key),
                  onTap: () => _toggle(s.key, visible.length),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: lastX == 0 ? 1 : lastX,
              minY: 0,
              maxY: scale.max,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: scale.interval,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.grey.withValues(alpha: 0.15),
                  strokeWidth: 1,
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final spot in spots)
                      LineTooltipItem(
                        '${visible[spot.barIndex].label}\n'
                        '${formatKgCompact(spot.y)} · '
                        '${DateFormat('dd/MM').format(first.add(Duration(days: spot.x.round())))}',
                        TextStyle(
                          color: colors[visible[spot.barIndex].key],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    interval: scale.interval,
                    getTitlesWidget: (value, meta) {
                      final step = value / scale.interval;
                      if ((step - step.round()).abs() > 0.001) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        child: Text(
                          formatAxisKg(value),
                          style: const TextStyle(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: dateInterval,
                    getTitlesWidget: (value, meta) {
                      final step = value / dateInterval;
                      if ((step - step.round()).abs() > 0.001) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        child: Text(
                          DateFormat('dd/MM')
                              .format(first.add(Duration(days: value.round()))),
                          style: const TextStyle(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                for (final s in visible)
                  LineChartBarData(
                    spots: [
                      for (final p in s.points) FlSpot(x(p.date), p.volumeKg),
                    ],
                    color: colors[s.key],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: visible.length == 1,
                      color: colors[s.key]!.withValues(alpha: 0.15),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    super.key,
    required this.series,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final VolumeSeries series;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final change = series.lastChange;
    final pct = change == null ? null : (change * 100).round();
    return FilterChip(
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      tooltip: series.fullName,
      avatar: CircleAvatar(
        radius: 6,
        backgroundColor: selected ? color : color.withValues(alpha: 0.3),
      ),
      label: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: series.label),
            if (pct != null && pct != 0)
              TextSpan(
                text: pct > 0 ? '  ▲ $pct%' : '  ▼ ${pct.abs()}%',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: pct > 0
                      ? const Color(0xFF66BB6A)
                      : const Color(0xFFEF5350),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
