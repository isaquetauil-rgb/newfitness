import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:newfitness/app/routes/app_routes.dart';

import 'package:newfitness/app/widgets/drawer_menu_button.dart';
import 'package:newfitness/app/widgets/tab_switch_signal.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/progress/logic/volume_comparison.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/utils/format.dart';
import 'package:newfitness/app/widgets/effects.dart';

import 'body_progress_screen.dart';
import 'exercise_progress_list.dart';
import 'workout_details.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TabController(length: 3, vsync: this);
    TabSwitchSignal.progress.addListener(_onSignal);
    _onSignal();
  }

  void _onSignal() {
    final index = TabSwitchSignal.progress.value;
    if (index != null) {
      _controller.animateTo(index);
      TabSwitchSignal.progress.value = null;
    }
  }

  @override
  void dispose() {
    TabSwitchSignal.progress.removeListener(_onSignal);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const DrawerMenuButton(),
        title: const Text('Progresso'),
        bottom: TabBar(
          controller: _controller,
          tabs: const [
            Tab(text: 'Gráficos'),
            Tab(text: 'Fotos'),
            Tab(text: 'Por exercício'),
          ],
        ),
      ),
      body: ScreenWatermark(
        icon: Icons.insights,
        child: TabBarView(
          controller: _controller,
          // "Fotos" fica no índice 1 de propósito — o menu lateral
          // (`app_drawer.dart`) navega direto pra esse índice; a aba nova vai
          // no fim pra não quebrar esse atalho.
          children: [
            const _WorkoutProgressTab(),
            const BodyProgressScreen(),
            _ExerciseProgressTab(uid: context.watch<AuthProvider>().user?.uid),
          ],
        ),
      ),
    );
  }
}

class _ExerciseProgressTab extends StatelessWidget {
  const _ExerciseProgressTab({required this.uid});

  final String? uid;

  @override
  Widget build(BuildContext context) {
    if (uid == null) {
      return const Center(child: Text('Faça login para ver seu progresso'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [ExerciseProgressList(uid: uid!)],
    );
  }
}

class _WorkoutProgressTab extends StatelessWidget {
  const _WorkoutProgressTab();

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user?.uid;
    final workoutProvider = context.read<WorkoutProvider>();

    return uid == null
        ? const Center(child: Text('Faça login para ver seu progresso'))
        : StreamBuilder<List<Workout>>(
            stream: workoutProvider.watchHistory(uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Não foi possível carregar seu histórico de treinos.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final workouts = (snapshot.data ?? [])
                ..sort((a, b) => a.date.compareTo(b.date));

              if (workouts.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Ainda não há treinos registrados.\nFinalize um treino para ver seu progresso aqui.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _SummaryRow(workouts: workouts),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(AppRoutes.myMonth),
                          icon: const Icon(Icons.calendar_view_month),
                          label: const Text('Meu mês'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(AppRoutes.myYear),
                          icon: const Icon(Icons.calendar_today),
                          label: const Text('Meu ano'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Volume por treino (kg)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 220,
                    child: _VolumeChart(workouts: workouts),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Histórico',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final w in workouts.reversed)
                    _WorkoutHistoryTile(workout: w),
                ],
              );
            },
          );
  }
}

/// Destaque do topo: quanto um treino normal do aluno move, em carros
/// ("≈ 4.800 kg · quase 5 carros"), e o total logo abaixo. O "?" explica
/// a conta.
class _SummaryRow extends StatelessWidget {
  final List<Workout> workouts;

  const _SummaryRow({required this.workouts});

  @override
  Widget build(BuildContext context) {
    final totalWorkouts = workouts.length;
    final totalVolume = workouts.fold<double>(
      0,
      (sum, w) => sum + w.totalVolume,
    );
    final average = totalWorkouts == 0 ? 0.0 : totalVolume / totalWorkouts;
    final shown = roundForDisplay(average);
    final phrase = carPhrase(average);
    final scheme = Theme.of(context).colorScheme;
    final onCard = scheme.onPrimaryContainer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: const Key('volume-hero'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.primaryContainer,
                Color.lerp(scheme.primaryContainer, scheme.tertiary, 0.35)!,
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cada treino seu move',
                      style: TextStyle(
                        color: onCard,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('volume-help'),
                    tooltip: 'O que é esse kg?',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.help_outline, color: onCard),
                    onPressed: () => _showVolumeHelp(context, workouts),
                  ),
                ],
              ),
              // Conta do zero até a média ao abrir a tela.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: shown),
                duration: const Duration(milliseconds: 1200),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => Text(
                  '≈ ${formatKg(roundForDisplay(value))}',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: onCard,
                  ),
                ),
              ),
              if (phrase != null) ...[
                const SizedBox(height: 6),
                Text(
                  '🚗  $phrase',
                  key: const Key('volume-comparison'),
                  style: TextStyle(
                    color: onCard,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Total: ${formatKgCompact(totalVolume)} em $totalWorkouts '
            'treino${totalWorkouts == 1 ? '' : 's'}',
            key: const Key('volume-total'),
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ),
      ],
    );
  }
}

class _VolumeChart extends StatelessWidget {
  final List<Workout> workouts;

  const _VolumeChart({required this.workouts});

  @override
  Widget build(BuildContext context) {
    final points = workouts.asMap().entries.map((entry) {
      return FlSpot(entry.key.toDouble(), entry.value.totalVolume);
    }).toList();

    final scale = _AxisScale.forMax(
      points.fold<double>(0, (m, p) => p.y > m ? p.y : m),
    );

    return LineChart(
      LineChartData(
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
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  '${formatKgCompact(spot.y)}\n'
                  '${DateFormat('dd/MM').format(workouts[spot.x.toInt()].date)}',
                  const TextStyle(fontWeight: FontWeight.w600),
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
              // Só os degraus redondos ("2 mil", "4 mil"...): sem o valor do
              // ponto mais alto encavalado em cima do degrau vizinho.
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
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= workouts.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('dd/MM').format(workouts[i].date),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: points,
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Explica o volume com uma conta de verdade do último treino do aluno.
void _showVolumeHelp(BuildContext context, List<Workout> workouts) {
  VolumeExample? example;
  for (final w in workouts.reversed) {
    example = volumeExampleOf(w);
    if (example != null) break;
  }
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            key: const Key('volume-help-sheet'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('O que é esse kg?', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              const Text(
                'É o volume do treino: em cada série, o peso vezes as '
                'repetições, tudo somado. Não é o peso que você levantou de '
                'uma vez — é o total que você moveu no treino inteiro.',
              ),
              if (example != null) ...[
                const SizedBox(height: 16),
                Text(
                  'Exemplo do seu treino: ${example.exerciseName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (reps, kg) in example.terms)
                        Text(
                          '$reps repetições × ${formatKg(kg)} = '
                          '${formatKg(reps * kg)}',
                        ),
                      const Divider(),
                      Text(
                        'Total: ${formatKg(example.totalKg)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Somando todos os exercícios do treino, sai o número de '
                  'cada treino no histórico.',
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Para que serve: se o volume sobe com o tempo (mais peso ou '
                'mais repetições), você está evoluindo. Aquecimento não '
                'entra na conta.',
              ),
              const SizedBox(height: 12),
              Text(
                'O carro é um carro popular de uns 1.000 kg — peso '
                'aproximado, só para dar noção do tamanho.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Escala do eixo do volume: começa em 0 e sobe em degraus redondos
/// (1, 2, 2,5 ou 5 × 10^n), com folga acima do maior treino.
class _AxisScale {
  const _AxisScale(this.max, this.interval);

  final double max;
  final double interval;

  factory _AxisScale.forMax(double highest) {
    if (highest <= 0) return const _AxisScale(1000, 250);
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
    return _AxisScale(
      interval * (steps + (highest % interval == 0 ? 1 : 0)),
      interval,
    );
  }
}

class _WorkoutHistoryTile extends StatelessWidget {
  final Workout workout;

  const _WorkoutHistoryTile({required this.workout});

  @override
  Widget build(BuildContext context) {
    // Toque abre os detalhes (séries, distância, tempo, RPE, anotações).
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(workout.name),
        subtitle: Text(
          '${DateFormat('dd/MM/yyyy').format(workout.date)} · ${workout.totalSets} séries'
          '${workout.importLabel == null ? '' : ' · ${workout.importLabel}'}',
        ),
        trailing: Text(formatKg(workout.totalVolume)),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [WorkoutDetails(workout: workout)],
      ),
    );
  }
}
