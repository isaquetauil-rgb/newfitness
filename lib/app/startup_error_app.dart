import 'package:flutter/material.dart';

/// Tela mostrada quando o app não consegue abrir (Firebase ou serviços do
/// celular falharam). Antes ficava uma tela branca, sem explicação.
class StartupErrorApp extends StatefulWidget {
  const StartupErrorApp({super.key, required this.onRetry});

  /// Tenta abrir de novo. Se der certo, quem chamou troca o app inteiro.
  final Future<void> Function() onRetry;

  @override
  State<StartupErrorApp> createState() => _StartupErrorAppState();
}

class _StartupErrorAppState extends State<StartupErrorApp> {
  bool _trying = false;

  Future<void> _retry() async {
    setState(() => _trying = true);
    try {
      await widget.onRetry();
    } finally {
      if (mounted) setState(() => _trying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 56),
                  const SizedBox(height: 16),
                  const Text(
                    'Não foi possível abrir o NewFitness',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Confira a internet e se o Google Play Services está '
                    'atualizado. Seus treinos salvos não foram perdidos.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('startup-retry'),
                    onPressed: _trying ? null : _retry,
                    child: Text(_trying ? 'Abrindo...' : 'Tentar de novo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
