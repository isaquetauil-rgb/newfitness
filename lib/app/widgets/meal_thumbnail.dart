import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:newfitness/app/theme/muted_color.dart';
import 'package:newfitness/shared/services/storage_service.dart';

/// Baixa os bytes de uma foto privada pelo caminho no Storage.
typedef MealBytesLoader = Future<Uint8List> Function(String path);

/// Miniatura da foto da refeição. Foto nova: baixada pelo caminho
/// ([storagePath]), passando pelas regras do Storage a cada acesso. Foto
/// antiga: pela URL ([url]). Se não carregar (sem internet, apagada,
/// endereço vazio, sem permissão), mostra um quadro com ícone.
class MealThumbnail extends StatefulWidget {
  const MealThumbnail({
    super.key,
    this.url = '',
    this.storagePath,
    required this.size,
    this.loader,
  });

  final String url;
  final String? storagePath;
  final double size;

  /// Para testes: troca o download pelo caminho.
  final MealBytesLoader? loader;

  /// Últimas fotos baixadas (as listas rolam e voltam): no máximo 40.
  static final _cache = <String, Uint8List>{};
  static const _cacheMax = 40;

  @visibleForTesting
  static void clearCache() => _cache.clear();

  @override
  State<MealThumbnail> createState() => _MealThumbnailState();
}

class _MealThumbnailState extends State<MealThumbnail> {
  Future<Uint8List>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MealThumbnail old) {
    super.didUpdateWidget(old);
    if (old.storagePath != widget.storagePath) _load();
  }

  void _load() {
    final path = widget.storagePath;
    if (path == null || path.isEmpty) {
      _bytes = null;
      return;
    }
    final cached = MealThumbnail._cache.remove(path);
    if (cached != null) {
      MealThumbnail._cache[path] = cached;
      _bytes = Future.value(cached);
      return;
    }
    final loader = widget.loader ?? StorageService().getBytes;
    _bytes = loader(path).then((data) {
      MealThumbnail._cache[path] = data;
      while (MealThumbnail._cache.length > MealThumbnail._cacheMax) {
        MealThumbnail._cache.remove(MealThumbnail._cache.keys.first);
      }
      return data;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final cacheWidth = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final placeholder = Container(
      key: const Key('meal-photo-unavailable'),
      width: size,
      height: size,
      color: context.softFill,
      alignment: Alignment.center,
      child: Icon(
        Icons.no_photography_outlined,
        color: context.mutedColor,
        semanticLabel: 'Foto indisponível',
      ),
    );
    Widget clip(Widget child) =>
        ClipRRect(borderRadius: BorderRadius.circular(10), child: child);

    final bytes = _bytes;
    if (bytes != null) {
      return FutureBuilder<Uint8List>(
        future: bytes,
        builder: (context, snap) {
          if (snap.hasError) return placeholder;
          if (!snap.hasData) {
            return SizedBox(
              key: const Key('meal-photo-loading'),
              width: size,
              height: size,
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return clip(
            Image.memory(
              snap.data!,
              key: const Key('meal-photo-private'),
              width: size,
              height: size,
              cacheWidth: cacheWidth,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
          );
        },
      );
    }

    final uri = Uri.tryParse(widget.url);
    if (uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty) {
      return placeholder;
    }
    return clip(
      Image.network(
        widget.url,
        width: size,
        height: size,
        cacheWidth: cacheWidth,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
