/// Versão atual da Política de privacidade e dos Termos de uso. Quem aceitou
/// uma versão menor (ou nunca aceitou, como as contas criadas antes desta
/// tela existir) precisa aceitar de novo ao entrar no app — ver
/// `AuthProvider.needsLegalAcceptance` e o `redirect` de `app_router.dart`.
///
/// Suba este número só quando o texto mudar de forma importante.
const int kLegalVersion = 1;

/// Os dois documentos legais do app, guardados como assets em Markdown
/// simples (títulos com `#`, parágrafos e listas com `-`).
enum LegalDocument {
  privacy('Política de privacidade', 'assets/legal/privacidade.md'),
  terms('Termos de uso', 'assets/legal/termos.md');

  const LegalDocument(this.title, this.assetPath);

  final String title;
  final String assetPath;
}

/// Um bloco do texto legal já interpretado.
sealed class LegalBlock {
  const LegalBlock(this.text);
  final String text;
}

class LegalHeading extends LegalBlock {
  const LegalHeading(super.text, this.level);

  /// 1 para `#`, 2 para `##`, 3 para `###` ou mais.
  final int level;
}

class LegalParagraph extends LegalBlock {
  const LegalParagraph(super.text);
}

class LegalBullet extends LegalBlock {
  const LegalBullet(super.text);
}

/// Interpreta o Markdown simples dos documentos legais: linhas que começam
/// com `#` viram títulos, com `- ` (ou `* `) viram itens de lista, e linhas
/// seguidas de texto comum formam um parágrafo (separado por linha vazia).
/// Não é um Markdown completo: negrito, links etc. aparecem como texto.
List<LegalBlock> parseLegalMarkdown(String source) {
  final blocks = <LegalBlock>[];
  final paragraph = <String>[];

  void flush() {
    if (paragraph.isEmpty) return;
    blocks.add(LegalParagraph(paragraph.join(' ')));
    paragraph.clear();
  }

  for (final raw in source.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
      continue;
    }
    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
    if (heading != null) {
      flush();
      final level = heading.group(1)!.length;
      blocks.add(LegalHeading(heading.group(2)!.trim(), level > 3 ? 3 : level));
      continue;
    }
    if (line.startsWith('- ') || line.startsWith('* ')) {
      flush();
      blocks.add(LegalBullet(line.substring(2).trim()));
      continue;
    }
    paragraph.add(line);
  }
  flush();
  return blocks;
}
