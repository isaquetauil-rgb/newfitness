import 'package:flutter/material.dart';

import 'package:newfitness/features/legal/logic/legal.dart';
import 'package:newfitness/features/legal/presentation/legal_document_screen.dart';

/// Mensagem quando a pessoa tenta continuar sem marcar as duas caixas.
const String legalConsentMissingMessage =
    'Para continuar, marque que leu e aceita os Termos de uso e a Política '
    'de privacidade, e que tem 18 anos ou mais (ou autorização do seu '
    'responsável).';

/// As duas caixas obrigatórias do aceite legal (cadastro e reaceite):
/// Termos + Política (os nomes abrem os textos) e maioridade/autorização.
class LegalConsentFields extends StatelessWidget {
  const LegalConsentFields({
    super.key,
    required this.acceptedTerms,
    required this.confirmedAge,
    required this.onTermsChanged,
    required this.onAgeChanged,
    this.showError = false,
  });

  final bool acceptedTerms;
  final bool confirmedAge;
  final ValueChanged<bool> onTermsChanged;
  final ValueChanged<bool> onAgeChanged;

  /// Mostra o erro se alguma caixa estiver desmarcada.
  final bool showError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final missing = !acceptedTerms || !confirmedAge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          key: const ValueKey('legal-accept-terms'),
          value: acceptedTerms,
          onChanged: (v) => onTermsChanged(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Li e aceito os '),
                _link(context, LegalDocument.terms, 'legal-link-terms'),
                const TextSpan(text: ' e a '),
                _link(context, LegalDocument.privacy, 'legal-link-privacy'),
              ],
            ),
          ),
        ),
        CheckboxListTile(
          key: const ValueKey('legal-accept-age'),
          value: confirmedAge,
          onChanged: (v) => onAgeChanged(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Tenho 18 anos ou mais, ou autorização do meu responsável',
          ),
        ),
        if (showError && missing)
          Padding(
            key: const ValueKey('legal-consent-error'),
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              legalConsentMissingMessage,
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
          ),
      ],
    );
  }

  InlineSpan _link(BuildContext context, LegalDocument doc, String key) {
    final color = Theme.of(context).colorScheme.primary;
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: InkWell(
        key: ValueKey(key),
        onTap: () => LegalDocumentScreen.open(context, doc),
        child: Text(
          doc.title,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: color,
          ),
        ),
      ),
    );
  }
}
