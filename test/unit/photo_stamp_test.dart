import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/stats/logic/photo_stamp.dart';
import 'package:newfitness/features/stats/presentation/workout_photo_screen.dart';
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

  test('limpa o @ digitado pelo aluno', () {
    expect(cleanInstagramHandle(' @Academia.Top '), 'Academia.Top');
    expect(
      cleanInstagramHandle('https://www.instagram.com/academia_top/?hl=pt'),
      'academia_top',
    );
    expect(cleanInstagramHandle('@'), '');
  });

  testWidgets('aluno escreve o @ da academia e ele fica guardado', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = LocalPrefs(await SharedPreferences.getInstance());
    // Assíncrono, como em setupInjector.
    getIt.registerSingletonAsync<LocalPrefs>(() async => prefs);
    await getIt.isReady<LocalPrefs>();
    addTearDown(() => getIt.unregister<LocalPrefs>());
    final photo = XFile.fromData(
      File('assets/branding/app_icon_1024.png').readAsBytesSync(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutPhotoScreen(photo: photo, workout: workout),
      ),
    );
    await tester.pump();
    expect(find.text('Marcar a academia'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gym-handle')));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(
      find.byKey(const ValueKey('gym-handle-field')),
      '@academia_top',
    );
    await tester.tap(find.byKey(const ValueKey('gym-handle-save')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('@academia_top'), findsOneWidget);
    expect(prefs.gymInstagram, 'academia_top');
    expect(tester.takeException(), isNull);
  });

  test('legenda marca a academia só quando há @', () {
    expect(workoutPhotoCaption(workout, handle: ''), isNot(contains('@')));
    expect(
      workoutPhotoCaption(workout, handle: 'academia'),
      contains('@academia'),
    );
  });
}
