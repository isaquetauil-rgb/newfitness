import 'package:flutter/material.dart';

import 'package:newfitness/features/body_map/logic/muscle_map_logic.dart';
import 'package:newfitness/features/body_map/presentation/body_map_view.dart';

/// Mapa muscular de tocar: toque num músculo mostra um balão com
/// [balloonFor]; toque fora fecha. Zoom por botão (+/−) e por toque duplo;
/// arrastar só funciona com zoom, para não brigar com a rolagem da tela.
class InteractiveBodyMap extends StatefulWidget {
  const InteractiveBodyMap({
    super.key,
    required this.intensities,
    required this.color,
    required this.balloonFor,
    this.female = false,
    this.semanticLabel = 'Mapa muscular, frente e costas',
  });

  final Map<MuscleRegion, double> intensities;
  final Color color;
  final bool female;
  final String Function(MuscleRegion region) balloonFor;
  final String semanticLabel;

  static const maxZoom = 3.0;

  @override
  State<InteractiveBodyMap> createState() => _InteractiveBodyMapState();
}

class _InteractiveBodyMapState extends State<InteractiveBodyMap> {
  final _zoom = TransformationController();
  MuscleRegion? _selected;
  Offset? _tapScene; // ponto tocado, no desenho (sem zoom)

  double get _scale => _zoom.value.getMaxScaleOnAxis();

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_onZoom);
  }

  void _onZoom() => setState(() {});

  @override
  void didUpdateWidget(InteractiveBodyMap old) {
    super.didUpdateWidget(old);
    if (old.female != widget.female) _selected = null;
  }

  @override
  void dispose() {
    _zoom
      ..removeListener(_onZoom)
      ..dispose();
    super.dispose();
  }

  void _tap(Offset scene, Size size) {
    final region = bodyMapRegionAt(scene, size, female: widget.female);
    setState(() {
      _selected = region == _selected ? null : region;
      _tapScene = scene;
    });
  }

  /// Zoom centrado em [focus] (ponto do desenho).
  void _setZoom(double scale, Size size, {Offset? focus}) {
    final s = scale.clamp(1.0, InteractiveBodyMap.maxZoom);
    if (s <= 1.0) {
      _zoom.value = Matrix4.identity();
      return;
    }
    // Foco: o ponto pedido; senão o músculo tocado; senão o meio da tela.
    final f =
        focus ??
        (_selected != null ? _tapScene : null) ??
        _zoom.toScene(size.center(Offset.zero));
    // Mantém o foco no centro da área, sem sair das bordas.
    var dx = size.width / 2 - f.dx * s;
    var dy = size.height / 2 - f.dy * s;
    dx = dx.clamp(size.width - size.width * s, 0.0);
    dy = dy.clamp(size.height - size.height * s, 0.0);
    _zoom.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final zoomed = _scale > 1.01;
        final selected = _selected;
        Widget? balloon;
        if (selected != null && _tapScene != null) {
          final p = MatrixUtils.transformPoint(_zoom.value, _tapScene!);
          const width = 220.0;
          final left = (p.dx - width / 2).clamp(0.0, size.width - width);
          final above = p.dy > 70;
          balloon = Positioned(
            left: left,
            width: width,
            top: above ? p.dy - 64 : p.dy + 16,
            child: IgnorePointer(
              child: Material(
                key: const Key('body-map-balloon'),
                elevation: 4,
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    widget.balloonFor(selected),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onInverseSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRect(
                child: InteractiveViewer(
                  transformationController: _zoom,
                  scaleEnabled: false,
                  panEnabled: zoomed,
                  minScale: 1,
                  maxScale: InteractiveBodyMap.maxZoom,
                  child: GestureDetector(
                    key: const Key('body-map-touch'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tap(d.localPosition, size),
                    onDoubleTapDown: (d) =>
                        _setZoom(zoomed ? 1 : 2, size, focus: d.localPosition),
                    onDoubleTap: () {},
                    child: SizedBox.fromSize(
                      size: size,
                      child: BodyMapView(
                        intensities: widget.intensities,
                        color: widget.color,
                        female: widget.female,
                        selected: selected,
                        semanticLabel: widget.semanticLabel,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ?balloon,
            Positioned(
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    key: const Key('body-map-zoom-in'),
                    tooltip: 'Aproximar',
                    visualDensity: VisualDensity.compact,
                    onPressed: _scale >= InteractiveBodyMap.maxZoom - 0.01
                        ? null
                        : () => _setZoom(_scale + 1, size),
                    icon: const Icon(Icons.zoom_in),
                  ),
                  IconButton.filledTonal(
                    key: const Key('body-map-zoom-out'),
                    tooltip: 'Afastar',
                    visualDensity: VisualDensity.compact,
                    onPressed: zoomed ? () => _setZoom(_scale - 1, size) : null,
                    icon: const Icon(Icons.zoom_out),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
