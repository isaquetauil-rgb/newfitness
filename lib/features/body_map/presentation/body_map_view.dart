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
  });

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

  static const duration = Duration(milliseconds: 650);

  @override
  State<BodyMapView> createState() => _BodyMapViewState();
}

class _BodyMapViewState extends State<BodyMapView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: BodyMapView.duration,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Curves.easeInOutCubic,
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

  /// Cor de cada músculo agora (no meio da animação, se estiver rodando).
  Map<MuscleRegion, Color> _current(Color base) {
    final t = _t.value;
    return {
      for (final r in {..._from.keys, ..._to.keys})
        r: Color.lerp(_from[r] ?? base, _to[r] ?? base, t)!,
    };
  }

  void _animateTo(Color base, {required bool fromCurrent}) {
    _from = fromCurrent ? _current(base) : const {};
    _to = _target(base);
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
    final front = widget.female
        ? _BodySide.of('femaleFront', femaleFrontPaths)
        : _BodySide.of('maleFront', maleFrontPaths);
    final back = widget.female
        ? _BodySide.of('femaleBack', femaleBackPaths)
        : _BodySide.of('maleBack', maleBackPaths);
    final base = _baseOf(context);
    return Semantics(
      label: 'Mapa muscular, frente e costas',
      child: AnimatedBuilder(
        animation: _t,
        builder: (context, _) => CustomPaint(
          painter: _BodyMapPainter(
            sides: [front, back],
            regionColors: _current(base),
            base: base,
            skin: widget.skinColor ?? scheme.outlineVariant,
            outline: scheme.outline.withValues(alpha: 0.5),
          ),
          child: const SizedBox.expand(),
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
  });

  final List<_BodySide> sides;

  /// Cor de cada músculo; quem não está aqui fica com [base].
  final Map<MuscleRegion, Color> regionColors;
  final Color base;
  final Color skin;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 12.0;
    final slotWidth = (size.width - gap) / sides.length;
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline;

    for (var i = 0; i < sides.length; i++) {
      final side = sides[i];
      final b = side.bounds;
      final scale = [
        slotWidth / b.width,
        size.height / b.height,
      ].reduce((a, c) => a < c ? a : c);
      final dx = i * (slotWidth + gap) + (slotWidth - b.width * scale) / 2;
      final dy = (size.height - b.height * scale) / 2;

      canvas.save();
      canvas.translate(dx, dy);
      canvas.scale(scale);
      canvas.translate(-b.left, -b.top);
      stroke.strokeWidth = 1 / scale;
      side.parts.forEach((slug, path) {
        final region = MuscleRegion.fromSlug(slug);
        if (region == null) {
          fill.color = skin; // cabeça, mãos, pés, joelhos...
        } else {
          fill.color = regionColors[region] ?? base;
        }
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      });
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BodyMapPainter old) =>
      old.sides != sides ||
      old.base != base ||
      old.skin != skin ||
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
