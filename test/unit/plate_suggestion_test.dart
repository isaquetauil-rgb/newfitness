import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/workout/logic/plate_calculator.dart';
import 'package:newfitness/features/workout/logic/progression/suggest_next.dart';
import 'package:newfitness/features/workout/logic/progression/workout_suggestion.dart';
import 'package:newfitness/shared/models/plate_setup.dart';

/// Carga sugerida na barra ajustada ao que as anilhas do aluno montam, sem
/// nunca passar da sugestão.
void main() {
  // Academia só com anilhas de 20, 10 e 5 kg (barra de 20 kg).
  const poucas = PlateSetup(platesKg: [20, 10, 5]);

  test('maior peso montável sem passar do pedido', () {
    expect(achievableAtMost(42.5, const PlateSetup()), 42.5); // 10 + 1,25
    expect(achievableAtMost(42.5, poucas), 40); // 10 de cada lado
    expect(achievableAtMost(49, poucas), 40); // 50 passaria
    expect(achievableAtMost(50, poucas), 50);
    expect(achievableAtMost(18, poucas), 18); // abaixo da barra: não mexe
  });

  test('sugestão que já fecha continua igual', () {
    const s = ProgressionSuggestion(
      weightKg: 60,
      targetReps: 8,
      reason: 'Suba para 60 kg.',
    );
    expect(identical(fitSuggestionToPlates(s, poucas), s), isTrue);
  });

  test('sugestão que não fecha desce para o que dá e explica', () {
    const s = ProgressionSuggestion(
      weightKg: 42.5,
      targetReps: 8,
      reason: 'Suba para 42,5 kg.',
    );
    final fit = fitSuggestionToPlates(s, poucas);
    expect(fit.weightKg, 40);
    expect(fit.targetReps, 8);
    expect(fit.reason, startsWith('Suba para 42,5 kg.'));
    expect(fit.reason, contains('o mais perto sem passar é 40 kg'));
  });
}
