import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'package:newfitness/features/workout/logic/workout_summary.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/utils/one_rep_max.dart';

/// Deixa só o usuário do Instagram: aceita "@academia", "academia" ou o link
/// do perfil. Vazio se não sobrar nada válido.
String cleanInstagramHandle(String raw) {
  var h = raw.trim();
  final link = RegExp(
    r'instagram\.com/([^/?#\s]+)',
    caseSensitive: false,
  ).firstMatch(h);
  if (link != null) h = link.group(1)!;
  h = h.replaceAll(RegExp(r'[^A-Za-z0-9._]'), '');
  return h.length > 30 ? h.substring(0, 30) : h;
}

/// Menor lado da foto com selo. O dobro do que o Instagram mostra (1080),
/// sem estourar a memória com fotos de 50 MP.
const stampedShortSide = 2160;

/// Nome curto do treino: só "Peitoral e tríceps", sem o título do plano (que
/// costuma ter o nome do aluno).
String photoWorkoutName(Workout workout) {
  final label = workout.source?.subWorkoutLabel.trim() ?? '';
  return label.isEmpty ? workout.name : label;
}

/// Legenda sugerida para o post. [handle]: @ da academia que o aluno
/// informou (vazio = sem marcação).
String workoutPhotoCaption(Workout workout, {String handle = ''}) {
  final clean = cleanInstagramHandle(handle);
  final mention = clean.isEmpty ? '' : ' @$clean';
  return 'Treino concluído: ${photoWorkoutName(workout)} 💪$mention\n'
      '#NewFitness #TreinoConcluído';
}

/// "52 min · 4.230 kg · 18 séries".
String stampStats(Workout workout) {
  final duration = formatWorkoutDuration(workout.durationSeconds);
  final sets = workout.totalSets;
  return [
    ?duration,
    if (workout.totalVolume > 0) formatKg(workout.totalVolume),
    '$sets ${sets == 1 ? 'série' : 'séries'}',
  ].join(' · ');
}

/// A foto com o selo da NewFitness e o resumo do treino no rodapé, em PNG
/// (sem perda). A foto original não é alterada.
Future<Uint8List> stampWorkoutPhoto(
  Uint8List photo,
  Workout workout, {
  ui.Image? logo,
  int shortSide = stampedShortSide,
  String handle = '',
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(photo);
  // Só reduz fotos maiores que o limite; nunca amplia.
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) => w <= h
        ? ui.TargetImageSize(width: w > shortSide ? shortSide : w)
        : ui.TargetImageSize(height: h > shortSide ? shortSide : h),
  );
  final image = (await codec.getNextFrame()).image;
  codec.dispose();

  final w = image.width.toDouble();
  final h = image.height.toDouble();
  // Todas as medidas proporcionais à foto (base: 360 de lado).
  final u = (w < h ? w : h) / 360;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawImage(image, Offset.zero, Paint());

  final band = Rect.fromLTWH(0, h - 130 * u, w, 130 * u);
  canvas.drawRect(
    band,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0xD9000000)],
      ).createShader(band),
  );

  TextPainter text(String value, double size, FontWeight weight) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: const Color(0xFFFFFFFF),
        fontSize: size * u,
        fontWeight: weight,
        fontFamily: 'Roboto',
      ),
    ),
    maxLines: 1,
    ellipsis: '…',
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: w - 64 * u);

  final stats = text(stampStats(workout), 14, FontWeight.w500);
  final name = text(photoWorkoutName(workout), 20, FontWeight.w800);
  var y = h - 16 * u - stats.height;
  stats.paint(canvas, Offset(16 * u, y));
  y -= name.height + 2 * u;
  name.paint(canvas, Offset(16 * u, y));

  final gym = cleanInstagramHandle(handle);
  final brand = text(
    gym.isEmpty ? 'NewFitness' : 'NewFitness · @$gym',
    13,
    FontWeight.w700,
  );
  final logoSize = logo == null ? 0.0 : 22 * u;
  y -= (logoSize > brand.height ? logoSize : brand.height) + 6 * u;
  if (logo != null) {
    final dst = Rect.fromLTWH(16 * u, y, logoSize, logoSize);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(dst, Radius.circular(5 * u)))
      ..drawImageRect(
        logo,
        Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.high,
      )
      ..restore();
  }
  brand.paint(
    canvas,
    Offset(
      16 * u + (logo == null ? 0 : logoSize + 7 * u),
      y + (logo == null ? 0 : (logoSize - brand.height) / 2),
    ),
  );

  final picture = recorder.endRecording();
  final result = await picture.toImage(image.width, image.height);
  picture.dispose();
  image.dispose();
  final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
  result.dispose();
  for (final t in [stats, name, brand]) {
    t.dispose();
  }
  return bytes!.buffer.asUint8List();
}
