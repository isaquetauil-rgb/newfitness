import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import 'package:newfitness/features/body_map/data/muscle_map_paths.dart';
import 'package:newfitness/features/body_map/logic/muscle_map_logic.dart';

/// Um lado do corpo já convertido de SVG para [Path], com a área ocupada.
class _BodySide {
  _BodySide(Map<String, List<String>> source)
    : parts = {
        for (final e in source.entries)
          e.key: e.value.fold(Path(), (path, d) {
            path.addPath(parseSvgPathData(d), Offset.zero);
            return path;
          }),
      } {
    var rect = Rect.zero;
    var first = true;
    for (final p in parts.values) {
      final b = p.getBounds();
      rect = first ? b : rect.expandToInclude(b);
      first = false;
    }
    bounds = rect;
  }

  final Map<String, Path> parts;
  late final Rect bounds;

  // Convertidos uma vez só (são ~100 KB de SVG).
  static final Map<String, _BodySide> _cache = {};
  static _BodySide of(String key, Map<String, List<String>> source) =>
      _cache.putIfAbsent(key, () => _BodySide(source));
}

/// Onde cada lado do corpo fica dentro do quadro: deslocamento e escala.
/// A MESMA conta serve para desenhar e para achar o músculo tocado.
class BodySideTransform {
  const BodySideTransform(this.offset, this.scale, this.source);

  /// Canto do desenho na tela.
  final Offset offset;
  final double scale;

  /// Área do desenho original (coordenadas do SVG).
  final Rect source;

  /// Ponto da tela → ponto do desenho original.
  Offset toSource(Offset p) => (p - offset) / scale + source.topLeft;
}

/// Frente e costas lado a lado em [size], com [gap] entre os dois.
List<BodySideTransform> bodyMapLayout(
  Size size,
  List<Rect> bounds, {
  double gap = 12,
}) {
  final slotWidth = (size.width - gap) / bounds.length;
  return [
    for (var i = 0; i < bounds.length; i++)
      () {
        final b = bounds[i];
        final scale = [
          slotWidth / b.width,
          size.height / b.height,
        ].reduce((a, c) => a < c ? a : c);
        return BodySideTransform(
          Offset(
            i * (slotWidth + gap) + (slotWidth - b.width * scale) / 2,
            (size.height - b.height * scale) / 2,
          ),
          scale,
          b,
        );
      }(),
  ];
}

List<_BodySide> _sidesFor(bool female) => female
    ? [
        _BodySide.of('femaleFront', femaleFrontPaths),
        _BodySide.of('femaleBack', femaleBackPaths),
      ]
    : [
        _BodySide.of('maleFront', maleFrontPaths),
        _BodySide.of('maleBack', maleBackPaths),
      ];

/// Músculo no ponto [p] de um mapa de tamanho [size] (`null`: fora de um
/// músculo — cabeça, mãos, fundo).
MuscleRegion? bodyMapRegionAt(Offset p, Size size, {bool female = false}) {
  final sides = _sidesFor(female);
  final layout = bodyMapLayout(size, [for (final s in sides) s.bounds]);
  for (var i = 0; i < sides.length; i++) {
    final local = layout[i].toSource(p);
    if (!sides[i].bounds.inflate(1).contains(local)) continue;
    // De trás para frente: o último desenhado fica por cima.
    final entries = sides[i].parts.entries.toList().reversed;
    for (final e in entries) {
      final region = MuscleRegion.fromSlug(e.key);
      if (region != null && e.value.contains(local)) return region;
    }
  }
  return null;
}

/// Cor de cada modo do mapa.
Color bodyMapColor(BodyMapMode mode, ColorScheme scheme) => switch (mode) {
  BodyMapMode.weekVolume => scheme.primary,
  BodyMapMode.recovering => Colors.deepOrange,
  BodyMapMode.forgotten => Colors.amber.shade700,
};

/// Corpo de frente e de costas, lado a lado, com cada músculo pintado
/// conforme [intensities] (0 a 1). Desenho: MuscleMap (MIT).
///
/// Animado: ao aparecer, os músculos "enchem" de cor; ao mudar de modo ou de
/// dados, cada músculo passa suavemente da cor antiga para a nova.
class BodyMapView extends StatefulWidget {
  const BodyMapView({
    super.key,
    required this.intensities,
    required this.color,
    this.female = false,
    this.baseColor,
    this.skinColor,
    this.animate = true,
    this.selected,
    this.semanticLabel = 'Mapa muscular, frente e costas',
  });

  /// O que o leitor de tela fala sobre o mapa.
  final String semanticLabel;

  /// Músculo tocado: contornado e "levantado".
  final MuscleRegion? selected;

  /// `false` desenha já pronto (ex.: cartão que vira imagem para
  /// compartilhar).
  final bool animate;

  final Map<MuscleRegion, double> intensities;
  final Color color;
  final bool female;

  /// Cor dos músculos sem treino e das partes sem músculo (cabeça, mãos...).
  /// Padrão: cores do tema.
  final Color? baseColor;
  final Color? skinColor;

  static const duration = Duration(milliseconds: 800);

  @override
  State<BodyMapView> createState() => _BodyMapViewState();
}

class _BodyMapViewState extends State<BodyMapView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: BodyMapView.duration,
  );

  // Cor de cada músculo no começo e no fim da animação atual.
  Map<MuscleRegion, Color> _from = const {};
  Map<MuscleRegion, Color> _to = const {};
  Color? _base;
  bool _started = false;

  Color _baseOf(BuildContext context) =>
      widget.baseColor ?? Theme.of(context).colorScheme.surfaceContainerHighest;

  Map<MuscleRegion, Color> _target(Color base) => {
    for (final e in widget.intensities.entries)
      if (e.value > 0) e.key: Color.lerp(base, widget.color, e.value)!,
  };

  // Ordem de entrada de cada músculo (0 = primeiro) na animação atual.
  Map<MuscleRegion, int> _rank = const {};

  /// Cor de cada músculo agora. Os músculos entram um depois do outro, do
  /// mais treinado para o menos: cada um anima em metade do tempo, com
  /// início escalonado.
  Map<MuscleRegion, Color> _current(Color base) {
    final t = _c.value;
    final n = _rank.length;
    return {
      for (final r in {..._from.keys, ..._to.keys})
        r: Color.lerp(_from[r] ?? base, _to[r] ?? base, _stagger(t, r, n))!,
    };
  }

  double _stagger(double t, MuscleRegion r, int n) {
    if (t >= 1) return 1;
    final i = _rank[r];
    if (i == null || n <= 1) return Curves.easeInOutCubic.transform(t);
    final start = 0.5 * i / (n - 1);
    final local = ((t - start) / 0.5).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(local);
  }

  void _animateTo(Color base, {required bool fromCurrent}) {
    _from = fromCurrent ? _current(base) : const {};
    _to = _target(base);
    final order = fillOrder(widget.intensities);
    _rank = {for (var i = 0; i < order.length; i++) order[i]: i};
    if (!widget.animate || reduceMotionOf(context)) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final base = _baseOf(context);
    if (!_started) {
      _started = true;
      _base = base;
      _animateTo(base, fromCurrent: false); // "enche" ao aparecer
    } else if (base != _base) {
      _base = base; // tema mudou: sem animação
      _from = _to = _target(base);
      _rank = const {};
      _c.value = 1;
    }
  }

  @override
  void didUpdateWidget(BodyMapView old) {
    super.didUpdateWidget(old);
    if (old.color != widget.color ||
        !_BodyMapPainter.sameMap(old.intensities, widget.intensities)) {
      _animateTo(_baseOf(context), fromCurrent: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = _baseOf(context);
    final dark = ThemeData.estimateBrightnessForColor(base) == Brightness.dark;
    return Semantics(
      label: widget.semanticLabel,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _BodyMapPainter(
              sides: _sidesFor(widget.female),
              regionColors: _current(base),
              base: base,
              skin: widget.skinColor ?? scheme.outlineVariant,
              outline: scheme.outline.withValues(alpha: 0.5),
              selected: widget.selected,
              highlight: dark ? Colors.white : scheme.onSurface,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// "Remover animações" do celular ligado.
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

class _BodyMapPainter extends CustomPainter {
  _BodyMapPainter({
    required this.sides,
    required this.regionColors,
    required this.base,
    required this.skin,
    required this.outline,
    this.selected,
    this.highlight = Colors.black,
  });

  final List<_BodySide> sides;

  /// Cor de cada músculo; quem não está aqui fica com [base].
  final Map<MuscleRegion, Color> regionColors;
  final Color base;
  final Color skin;
  final Color outline;
  final MuscleRegion? selected;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = bodyMapLayout(size, [for (final s in sides) s.bounds]);
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline;

    for (var i = 0; i < sides.length; i++) {
      final side = sides[i];
      final t = layout[i];
      final b = side.bounds;
      final drawn = Rect.fromLTWH(
        t.offset.dx,
        t.offset.dy,
        b.width * t.scale,
        b.height * t.scale,
      );

      // Sombra oval no chão (gradiente, sem blur): um círculo com degradê
      // achatado na horizontal.
      final floorW = drawn.width * 0.7;
      final floorH = (drawn.height * 0.05).clamp(6.0, 20.0);
      final floorCenter = Offset(drawn.center.dx, drawn.bottom - floorH * 0.3);
      canvas.save();
      canvas.translate(floorCenter.dx, floorCenter.dy);
      canvas.scale(floorW / floorH, 1);
      final circle = Rect.fromCircle(center: Offset.zero, radius: floorH / 2);
      canvas.drawOval(
        circle,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.black.withValues(alpha: 0.20),
              Colors.black.withValues(alpha: 0),
            ],
          ).createShader(circle),
      );
      canvas.restore();

      // Corpo numa camada própria, para a luz pegar só nele.
      canvas.saveLayer(drawn.inflate(2), Paint());
      canvas.save();
      canvas.translate(t.offset.dx, t.offset.dy);
      canvas.scale(t.scale);
      canvas.translate(-b.left, -b.top);
      stroke.strokeWidth = 1 / t.scale;
      side.parts.forEach((slug, path) {
        final region = MuscleRegion.fromSlug(slug);
        fill.color = region == null
            ? skin // cabeça, mãos, pés, joelhos...
            : regionColors[region] ?? base;
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      });
      canvas.restore();
      // Luz de cima: clareia em cima, escurece de leve embaixo.
      canvas.drawRect(
        drawn.inflate(2),
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0),
              Colors.black.withValues(alpha: 0.10),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(drawn),
      );
      canvas.restore();

      // Músculo tocado: "levanta" (sombra embaixo, um pouco maior) e ganha
      // contorno forte.
      final sel = selected;
      if (sel != null) {
        canvas.save();
        canvas.translate(t.offset.dx, t.offset.dy);
        canvas.scale(t.scale);
        canvas.translate(-b.left, -b.top);
        side.parts.forEach((slug, path) {
          if (MuscleRegion.fromSlug(slug) != sel) return;
          final pb = path.getBounds();
          final lifted = path.transform(
            (Matrix4.identity()
                  ..translateByDouble(pb.center.dx, pb.center.dy, 0, 1)
                  ..scaleByDouble(1.06, 1.06, 1, 1)
                  ..translateByDouble(-pb.center.dx, -pb.center.dy, 0, 1))
                .storage,
          );
          canvas.drawPath(
            lifted.shift(Offset(0, 3 / t.scale)),
            Paint()..color = Colors.black.withValues(alpha: 0.28),
          );
          fill.color = regionColors[sel] ?? base;
          canvas.drawPath(lifted, fill);
          canvas.drawPath(
            lifted,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2 / t.scale
              ..color = highlight,
          );
        });
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_BodyMapPainter old) =>
      old.sides != sides ||
      old.base != base ||
      old.skin != skin ||
      old.selected != selected ||
      old.highlight != highlight ||
      !_sameColors(old.regionColors, regionColors);

  static bool _sameColors(
    Map<MuscleRegion, Color> a,
    Map<MuscleRegion, Color> b,
  ) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  static bool sameMap(
    Map<MuscleRegion, double> a,
    Map<MuscleRegion, double> b,
  ) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}
