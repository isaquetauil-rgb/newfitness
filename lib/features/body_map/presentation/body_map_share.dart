import 'package:flutter/material.dart';

import 'package:newfitness/features/body_map/logic/muscle_map_logic.dart';
import 'package:newfitness/features/body_map/presentation/body_map_screen.dart';
import 'package:newfitness/features/body_map/presentation/body_map_view.dart';
import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/features/stats/presentation/share_card.dart';

const _green = Color(0xFF4CC98A);
const _muted = Color(0xFF8A94A6);

String _two(int n) => n.toString().padLeft(2, '0');

/// Abre a prévia do cartão "Meu mapa muscular" com o botão Compartilhar.
/// Só músculos e séries da semana: sem nome, peso, fotos ou saúde.
Future<void> openBodyMapShare(
  BuildContext context, {
  required MuscleMapData data,
  required DateTime now,
  bool female = false,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Compartilhar mapa')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ShareCardPreview(
              fileName: 'mapa-muscular-newfitness.png',
              card: BodyMapShareCard(data: data, now: now, female: female),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Cartão 9:16 do mapa da semana, na moldura escura com a marca.
class BodyMapShareCard extends StatelessWidget {
  const BodyMapShareCard({
    super.key,
    required this.data,
    required this.now,
    this.female = false,
  });

  final MuscleMapData data;
  final DateTime now;
  final bool female;

  @override
  Widget build(BuildContext context) {
    final start = WeekSummary.weekStartOf(now);
    final top = data.weekSets.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = data.weekSets.values.fold<double>(0, (a, b) => a + b);
    return ShareCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Meu mapa muscular',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          Text(
            'Semana de ${_two(start.day)}/${_two(start.month)}',
            style: const TextStyle(color: _muted),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: BodyMapView(
              animate: false,
              intensities: data.intensities(BodyMapMode.weekVolume, now),
              color: _green,
              female: female,
              baseColor: const Color(0xFF2E343A),
              skinColor: const Color(0xFF3A4148),
            ),
          ),
          const SizedBox(height: 12),
          if (top.isEmpty)
            const Text(
              'Semana começando. Bora treinar!',
              style: TextStyle(color: _muted),
            )
          else ...[
            Text(
              '${top.length} ${top.length == 1 ? 'músculo' : 'músculos'} · '
              '${formatSets(total)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final e in top.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 8, color: _green),
                    const SizedBox(width: 8),
                    Expanded(child: Text(e.key.label)),
                    Text(
                      formatSets(e.value),
                      style: const TextStyle(color: _muted),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
