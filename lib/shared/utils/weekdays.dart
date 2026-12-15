/// Dias da semana no padrão do Dart: 1 = segunda ... 7 = domingo.
const weekdayShortNames = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

final _patterns = [
  RegExp(r'\bseg(unda)?\b'),
  RegExp(r'\bter(ca)?\b'),
  RegExp(r'\bqua(rta)?\b'),
  RegExp(r'\bqui(nta)?\b'),
  RegExp(r'\bsex(ta)?\b'),
  RegExp(r'\bsab(ado)?\b'),
  RegExp(r'\bdom(ingo)?\b'),
];

/// Dias escritos no nome do treino ("Quarta – Peitoral", "Seg/Qui"). Serve
/// aos planos antigos, que só têm o dia no nome.
List<int> weekdaysFromLabel(String label) {
  final text = label.toLowerCase().replaceAll('ç', 'c').replaceAll('á', 'a');
  return [
    for (var i = 0; i < 7; i++)
      if (_patterns[i].hasMatch(text)) i + 1,
  ];
}

/// "Seg, Qua".
String weekdaysText(Iterable<int> days) =>
    days.map((d) => weekdayShortNames[d - 1]).join(', ');
