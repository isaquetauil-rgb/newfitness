import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/legal/presentation/legal_consent_fields.dart';

/// Aceite obrigatório dos Termos de uso e da Política de privacidade para
/// quem ainda não aceitou a versão atual (contas criadas antes do aceite no
/// cadastro). Não dá para pular nem voltar: ou aceita, ou sai da conta. O
/// `redirect` de `app_router.dart` traz para cá enquanto
/// `AuthProvider.needsLegalAcceptance` for true e devolve para o início
/// assim que o aceite é gravado.
class LegalAcceptScreen extends StatefulWidget {
  const LegalAcceptScreen({super.key});

  @override
  State<LegalAcceptScreen> createState() => _LegalAcceptScreenState();
}

class _LegalAcceptScreenState extends State<LegalAcceptScreen> {
  bool _acceptedTerms = false;
  bool _confirmedAge = false;
  bool _showError = false;
  bool _saving = false;

  Future<void> _accept() async {
    if (!_acceptedTerms || !_confirmedAge) {
      setState(() => _showError = true);
      return;
    }
    setState(() => _saving = true);
    final ok = await context.read<AuthProvider>().acceptLegalTerms();
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar. Tente de novo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Termos e privacidade'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Icon(Icons.privacy_tip_outlined, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Atualizamos nossos documentos',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Para continuar usando o NewFitness, leia e aceite os Termos '
                'de uso e a Política de privacidade. Eles explicam quais dados '
                'guardamos (inclusive os de saúde), com quem compartilhamos e '
                'como baixar ou apagar seus dados.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              LegalConsentFields(
                acceptedTerms: _acceptedTerms,
                confirmedAge: _confirmedAge,
                showError: _showError,
                onTermsChanged: (v) => setState(() => _acceptedTerms = v),
                onAgeChanged: (v) => setState(() => _confirmedAge = v),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('legal-accept-submit'),
                onPressed: _saving ? null : _accept,
                child: Text(_saving ? 'Salvando...' : 'Aceitar e continuar'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('legal-accept-sign-out'),
                onPressed: _saving
                    ? null
                    : () => context.read<AuthProvider>().signOut(),
                child: const Text('Sair da conta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
