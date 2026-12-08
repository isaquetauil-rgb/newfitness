// Gera o ícone do app (Android, iOS e assets/branding) desenhado por código.
// Rodar:  flutter test tool/gerar_icone_test.dart
// Não faz parte da suíte normal de testes (fica fora de test/).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _green = Color(0xFF43A047);
const _blue = Color(0xFF1E88E5);

/// Halter branco inclinado, centrado em [c], com largura total [w].
void _dumbbell(Canvas canvas, Offset c, double w, {bool shadow = true}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(-math.pi / 4);
  final white = Paint()..color = Colors.white;
  final bar = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w * 0.62, height: w * 0.075),
    Radius.circular(w * 0.04),
  );
  final plates = <RRect>[];
  for (final side in [-1.0, 1.0]) {
    // anilha grande, anilha média e a ponta
    final specs = [
      (0.30, 0.106, 0.56),
      (0.395, 0.096, 0.40),
      (0.47, 0.066, 0.18),
    ];
    for (final (x, width, height) in specs) {
      plates.add(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * w * x, 0),
            width: w * width,
            height: w * height,
          ),
          Radius.circular(w * 0.03),
        ),
      );
    }
  }
  if (shadow) {
    final s = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.02);
    canvas.save();
    canvas.translate(w * 0.012, w * 0.02);
    canvas.drawRRect(bar, s);
    for (final p in plates) {
      canvas.drawRRect(p, s);
    }
    canvas.restore();
  }
  canvas.drawRRect(bar, white);
  for (final p in plates) {
    canvas.drawRRect(p, white);
  }
  canvas.restore();
}

void _background(Canvas canvas, double s, {double radius = 0}) {
  final rect = Rect.fromLTWH(0, 0, s, s);
  final paint = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_green, _blue],
    ).createShader(rect);
  canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
  // brilho suave no canto de cima
  final glow = Paint()
    ..shader = RadialGradient(
      center: const Alignment(-0.7, -0.8),
      radius: 0.9,
      colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)],
    ).createShader(rect);
  canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), glow);
}

Future<void> _save(String path, int size, void Function(Canvas, double) draw) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  draw(canvas, size.toDouble());
  final img = await rec.endRecording().toImage(size, size);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// Ícone cheio (quadrado), para iOS e loja.
void _full(Canvas c, double s) {
  _background(c, s);
  _dumbbell(c, Offset(s / 2, s / 2), s * 0.72);
}

/// Ícone antigo do Android (antes do 8): cantos arredondados.
void _legacy(Canvas c, double s) {
  _background(c, s, radius: s * 0.22);
  _dumbbell(c, Offset(s / 2, s / 2), s * 0.68);
}

/// Frente do ícone adaptável (432 px, área segura = 66% do centro).
void _foreground(Canvas c, double s) {
  _dumbbell(c, Offset(s / 2, s / 2), s * 0.52, shadow: false);
}

void main() {
  test('gera os ícones', () async {
    const res = 'android/app/src/main/res';
    const mip = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in mip.entries) {
      await _save('$res/mipmap-${e.key}/ic_launcher.png', e.value, _legacy);
    }
    await _save('$res/drawable-nodpi/ic_launcher_foreground.png', 432, _foreground);
    await _save('assets/branding/app_icon_1024.png', 1024, _full);

    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final re = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png');
    for (final f in Directory(ios).listSync().whereType<File>()) {
      final m = re.firstMatch(f.uri.pathSegments.last);
      if (m == null) continue;
      final px = (double.parse(m[1]!) * int.parse(m[2]!)).round();
      await _save(f.path, px, _full);
    }
  });
}
