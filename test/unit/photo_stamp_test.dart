import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/stats/logic/photo_stamp.dart';
import 'package:newfitness/shared/models/workout.dart';

Future<Uint8List> _photo(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawPaint(ui.Paint()..color = const ui.Color(0xFF3366CC));
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<(int, int)> _sizeOf(Uint8List png) async {
  final frame = await (await ui.instantiateImageCodec(png)).getNextFrame();
  return (frame.image.width, frame.image.height);
}

/// Selo da foto pós-treino.
void main() {
  final workout = Workout(
    id: 'w',
    userId: 'u',
    date: DateTime(2026),
    name: 'Peitoral e tríceps',
    durationSeconds: 3120,
  );

  testWidgets('mantém o tamanho da foto dentro do limite', (tester) async {
    await tester.runAsync(() async {
      final out = await stampWorkoutPhoto(await _photo(300, 400), workout);
      expect(await _sizeOf(out), (300, 400));
    });
  });

  testWidgets('foto gigante reduz pelo menor lado, sem deformar', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final tall = await stampWorkoutPhoto(
        await _photo(600, 800),
        workout,
        shortSide: 300,
      );
      expect(await _sizeOf(tall), (300, 400));
      final wide = await stampWorkoutPhoto(
        await _photo(800, 600),
        workout,
        shortSide: 300,
      );
      expect(await _sizeOf(wide), (400, 300));
    });
  });

  test('usa o nome curto do treino, sem o título do plano', () {
    final fromPlan = Workout(
      id: 'w',
      userId: 'u',
      date: DateTime(2026),
      name: 'Treino da Ana · Peito',
      source: const WorkoutSource(
        planId: 'p',
        planTitle: 'Treino da Ana',
        subWorkoutLabel: 'Peito',
      ),
    );
    expect(
      workoutPhotoCaption(fromPlan),
      startsWith('Treino concluído: Peito'),
    );
  });

  test('legenda marca a academia só quando há @', () {
    expect(workoutPhotoCaption(workout, handle: ''), isNot(contains('@')));
    expect(
      workoutPhotoCaption(workout, handle: 'academia'),
      contains('@academia'),
    );
  });
}
