import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/logging/app_logger.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/stats/logic/photo_stamp.dart';
import 'package:newfitness/shared/models/workout.dart';

final _log = AppLogger.of('WorkoutPhoto');

/// Câmera ou galeria → prévia → compartilhar (Instagram, WhatsApp...).
///
/// Usa a câmera do próprio celular e não comprime nada. A foto não é
/// enviada para o NewFitness: só sai do celular se o aluno compartilhar.
Future<void> openWorkoutPhoto(BuildContext context, Workout workout) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Mostre seu treino!',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            subtitle: Text('Tire uma no espelho e marque a sua academia.'),
          ),
          ListTile(
            key: const ValueKey('photo-camera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tirar foto agora'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            key: const ValueKey('photo-gallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Escolher da galeria'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return;
  try {
    // Sem imageQuality/maxWidth de propósito: foto original.
    final photo = await ImagePicker().pickImage(source: source);
    if (photo == null || !navigator.mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WorkoutPhotoScreen(photo: photo, workout: workout),
      ),
    );
  } catch (e, st) {
    _log.warning('Não foi possível abrir a câmera/galeria', e, st);
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível abrir a câmera ou a galeria. Confira a '
          'permissão nas configurações do celular.',
        ),
      ),
    );
  }
}

class WorkoutPhotoScreen extends StatefulWidget {
  const WorkoutPhotoScreen({
    super.key,
    required this.photo,
    required this.workout,
  });

  final XFile photo;
  final Workout workout;

  @override
  State<WorkoutPhotoScreen> createState() => _WorkoutPhotoScreenState();
}

class _WorkoutPhotoScreenState extends State<WorkoutPhotoScreen> {
  Uint8List? _original;
  Uint8List? _stamped;
  bool _stampFailed = false;
  bool _withStamp = true;
  bool _sharing = false;

  /// Guardado no celular: o aluno informa uma vez só.
  final LocalPrefs? _prefs =
      getIt.isRegistered<LocalPrefs>() && getIt.isReadySync<LocalPrefs>()
      ? getIt<LocalPrefs>()
      : null;
  late String _gym = _prefs?.gymInstagram ?? '';

  Future<void> _editGym() async {
    final typed = await showDialog<String>(
      context: context,
      builder: (_) => _GymHandleDialog(initial: _gym),
    );
    if (typed == null || !mounted) return;
    final gym = cleanInstagramHandle(typed);
    if (gym == _gym) return;
    setState(() {
      _gym = gym;
      _stamped = null; // refaz o selo com o novo @
    });
    _prefs?.setGymInstagram(gym);
    await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gym = _gym;
    try {
      final original = _original ?? await widget.photo.readAsBytes();
      if (!mounted) return;
      setState(() => _original = original);
      final logo = await _loadLogo();
      final stamped = await stampWorkoutPhoto(
        original,
        widget.workout,
        logo: logo,
        handle: gym,
      );
      logo?.dispose();
      // O @ mudou enquanto o selo era feito: vale o mais novo.
      if (mounted && gym == _gym) setState(() => _stamped = stamped);
    } catch (e, st) {
      _log.warning('Falha ao pôr o selo na foto', e, st);
      // Ainda dá para compartilhar a original.
      if (mounted) {
        setState(() {
          _stampFailed = true;
          _withStamp = false;
        });
      }
    }
  }

  Future<ui.Image?> _loadLogo() async {
    try {
      final data = await rootBundle.load('assets/branding/app_icon_1024.png');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: 256,
      );
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  Future<void> _share() async {
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    final caption = workoutPhotoCaption(widget.workout, handle: _gym);
    try {
      // O Instagram costuma ignorar o texto enviado: fica copiado.
      await Clipboard.setData(ClipboardData(text: caption));
      messenger.showSnackBar(
        const SnackBar(content: Text('Legenda copiada: é só colar no post.')),
      );
      const name = 'treino-newfitness.png';
      await SharePlus.instance.share(
        _withStamp
            ? ShareParams(
                files: [
                  XFile.fromData(_stamped!, mimeType: 'image/png', name: name),
                ],
                fileNameOverrides: const [name],
                text: caption,
              )
            : ShareParams(files: [widget.photo], text: caption),
      );
    } catch (e, st) {
      _log.warning('Falha ao compartilhar a foto', e, st);
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível compartilhar a foto.')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _withStamp ? _stamped : _original;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Foto do treino')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: shown == null
                      ? const CircularProgressIndicator()
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          // Reduzida só na prévia da tela.
                          child: Image.memory(
                            shown,
                            fit: BoxFit.contain,
                            cacheWidth: 1080,
                            gaplessPlayback: true,
                          ),
                        ),
                ),
              ),
              SwitchListTile(
                key: const ValueKey('photo-stamp-switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Colocar o selo da NewFitness'),
                subtitle: Text(
                  _withStamp
                      ? 'Com o resumo do treino, em alta resolução.'
                      : 'Foto original da câmera, sem nenhuma mudança.',
                ),
                value: _withStamp,
                onChanged: _stampFailed || _sharing
                    ? null
                    : (v) => setState(() => _withStamp = v),
              ),
              ListTile(
                key: const ValueKey('gym-handle'),
                contentPadding: EdgeInsets.zero,
                title: Text(_gym.isEmpty ? 'Marcar a academia' : '@$_gym'),
                subtitle: Text(
                  _gym.isEmpty
                      ? 'Escreva o @ da sua academia no Instagram.'
                      : 'Sua academia sai marcada na legenda.',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _sharing ? null : _editGym,
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('share-photo'),
                  onPressed: shown == null || _sharing ? null : _share,
                  icon: const Icon(Icons.share),
                  label: const Text('Postar no Instagram ou WhatsApp'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'A foto fica só no seu celular. Se aparecer mais alguém, '
                'peça permissão antes de postar.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GymHandleDialog extends StatefulWidget {
  const _GymHandleDialog({required this.initial});

  final String initial;

  @override
  State<_GymHandleDialog> createState() => _GymHandleDialogState();
}

class _GymHandleDialogState extends State<_GymHandleDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('@ da sua academia'),
    content: TextField(
      key: const ValueKey('gym-handle-field'),
      controller: _ctrl,
      autofocus: true,
      autocorrect: false,
      decoration: const InputDecoration(
        prefixText: '@',
        hintText: 'suaacademia',
        helperText: 'Fica guardado. Deixe vazio para não marcar.',
        helperMaxLines: 2,
      ),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const ValueKey('gym-handle-save'),
        onPressed: () => Navigator.pop(context, _ctrl.text),
        child: const Text('Salvar'),
      ),
    ],
  );
}
