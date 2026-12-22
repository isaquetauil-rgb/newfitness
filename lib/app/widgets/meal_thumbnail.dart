import 'package:flutter/material.dart';
import 'package:newfitness/app/theme/muted_color.dart';

/// Miniatura da foto da refeição. Se a foto não carregar (sem internet,
/// apagada, endereço vazio), mostra um quadro com ícone em vez de um erro.
class MealThumbnail extends StatelessWidget {
  const MealThumbnail({super.key, required this.url, required this.size});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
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
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty) {
      return placeholder;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
