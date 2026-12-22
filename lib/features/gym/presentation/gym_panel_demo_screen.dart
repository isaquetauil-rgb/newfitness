import 'package:flutter/material.dart';

/// SIMULAÇÃO do painel do dono da academia, com dados fictícios, para
/// mostrar a academias e validar a ideia antes de construir de verdade.
/// Não lê nem grava nada no Firebase.
class GymPanelDemoScreen extends StatelessWidget {
  const GymPanelDemoScreen({super.key});

  static const _students = 86;
  static const _trained = 61;
  static const _missing = 9;
  static const _lastWeekPercent = 67;

  static const _coaches = [
    ('Rafael', 26, 54),
    ('Juliana', 28, 75),
    ('Marcos', 32, 88),
  ];

  static const _attention = [('Ana', 15), ('Pedro', 12), ('Carla', 11)];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final percent = (_trained * 100 / _students).round();
    final diff = percent - _lastWeekPercent;
    return Scaffold(
      appBar: AppBar(title: const Text('Painel da academia')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            key: const Key('gym-demo-banner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.science_outlined, color: scheme.onTertiaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Demonstração com dados fictícios',
                    style: TextStyle(color: scheme.onTertiaryContainer),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Cartão-herói: "a academia vai bem?" em 3 segundos.
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF4CC98A), Color(0xFF2E9E6B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Academia Exemplo'),
                  const SizedBox(height: 6),
                  Text(
                    '$percent% treinaram esta semana',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${diff >= 0 ? '▲' : '▼'} ${diff.abs()}% '
                          'vs semana passada',
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        'Academia no ritmo',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stat(
                context,
                Icons.groups_outlined,
                '$_students',
                'alunos',
                const Color(0xFF42A5F5),
                dark,
              ),
              const SizedBox(width: 8),
              _stat(
                context,
                Icons.fitness_center,
                '$_trained',
                'treinaram',
                const Color(0xFF4CAF50),
                dark,
              ),
              const SizedBox(width: 8),
              _stat(
                context,
                Icons.warning_amber_rounded,
                '$_missing',
                'sumidos',
                const Color(0xFFE53935),
                dark,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Quem precisa de atenção',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF3A2E1A) : const Color(0xFFFFF8EE),
              borderRadius: BorderRadius.circular(12),
              border: const Border(
                left: BorderSide(color: Color(0xFFFFA000), width: 4),
              ),
            ),
            child: Column(
              children: [
                for (final (name, days) in _attention)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.circle,
                      size: 10,
                      color: days >= 14
                          ? const Color(0xFFE53935)
                          : const Color(0xFFFFA000),
                    ),
                    title: Text('$name · $days dias sem treinar'),
                    trailing: IconButton(
                      tooltip: 'Chamar no WhatsApp',
                      icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                      onPressed: () => _demoOnly(context),
                    ),
                  ),
                TextButton(
                  onPressed: () => _demoOnly(context),
                  child: const Text('Ver todos ($_missing)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Personais', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final (name, students, active) in _coaches)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(name)),
                      Text(
                        '$students alunos · $active% ativos',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: active / 100,
                      minHeight: 8,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: active >= 75
                          ? const Color(0xFF4CAF50)
                          : active >= 55
                          ? const Color(0xFFFFA000)
                          : const Color(0xFFE53935),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.lock_outline, size: 14, color: scheme.outline),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Treino e saúde de cada aluno ficam só com o personal.',
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _demoOnly(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Na demonstração isto não abre nada.')),
    );
  }

  Widget _stat(
    BuildContext context,
    IconData icon,
    String value,
    String label,
    Color color,
    bool dark,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: dark ? 0.18 : 0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(label),
          ],
        ),
      ),
    );
  }
}
