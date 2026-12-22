import 'package:flutter/material.dart';

import 'package:newfitness/features/legal/logic/legal.dart';

/// Mostra a Política de privacidade ou os Termos de uso (asset em Markdown
/// simples). Abre tanto pelas rotas próprias quanto direto pelo
/// `Navigator` (cadastro e tela de aceite), por isso não depende do
/// go_router.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({super.key, required this.document, this.source});

  final LegalDocument document;

  /// Para testes: o texto já carregado (sem ler o asset).
  final String? source;

  /// Abre o documento por cima da tela atual.
  static Future<void> open(BuildContext context, LegalDocument document) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LegalDocumentScreen(document: document),
        ),
      );

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  Future<String>? _text;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _text ??= widget.source != null
        ? Future.value(widget.source)
        : DefaultAssetBundle.of(context)
              .loadString(widget.document.assetPath, cache: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.document.title)),
      body: FutureBuilder<String>(
        future: _text,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Não foi possível abrir o documento.'),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return LegalMarkdownView(source: snap.data!);
        },
      ),
    );
  }
}

/// Renderiza o Markdown simples dos documentos legais.
class LegalMarkdownView extends StatelessWidget {
  const LegalMarkdownView({super.key, required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocks = parseLegalMarkdown(source);
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          for (final block in blocks)
            switch (block) {
              LegalHeading(:final text, :final level) => Padding(
                padding: EdgeInsets.only(top: level == 1 ? 0 : 16, bottom: 8),
                child: Text(
                  text,
                  style: level == 1
                      ? theme.textTheme.headlineSmall
                      : level == 2
                      ? theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        )
                      : theme.textTheme.titleSmall,
                ),
              ),
              LegalParagraph(:final text) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(text),
              ),
              LegalBullet(:final text) => Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(text)),
                  ],
                ),
              ),
            },
        ],
      ),
    );
  }
}
