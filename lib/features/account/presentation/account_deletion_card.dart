import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/account/logic/account_deletion.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/support/data/support_service.dart';
import 'package:newfitness/shared/models/support.dart';
import 'package:newfitness/shared/models/user_profile.dart';

/// Envia o pedido de exclusão. Padrão: mensagem no canal de apoio.
typedef AccountDeletionRequester = Future<void> Function(
  UserProfile profile,
  String reason,
);

Future<void> sendAccountDeletionRequest(
  UserProfile profile,
  String reason, {
  SupportService? service,
}) {
  return (service ?? SupportService()).send(
    studentUid: profile.uid,
    studentName: profile.name,
    from: SupportAuthor.student,
    text: accountDeletionRequestText(email: profile.email, reason: reason),
  );
}

/// Bloco "Excluir minha conta" (Perfil > Privacidade). Exigido pelas lojas.
class AccountDeletionCard extends StatelessWidget {
  const AccountDeletionCard({super.key, this.requester});

  /// Para testes: troca o envio do pedido.
  final AccountDeletionRequester? requester;

  Future<void> _start(BuildContext context) async {
    final profile = context.read<AuthProvider>().profile;
    if (profile == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ConfirmDeletionDialog(),
    );
    if (reason == null) return;
    try {
      await (requester ?? sendAccountDeletionRequest)(profile, reason);
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 6),
          content: Text(
            'Pedido enviado. A equipe confirma pelo canal de apoio e apaga '
            'a conta em até $accountDeletionDays dias.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível enviar o pedido. Verifique a conexão e tente '
            'de novo.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Excluir minha conta',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: scheme.error,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Apaga a sua conta e todos os seus dados: perfil, treinos, fotos, '
          'refeições, planos e conversas. Se quiser guardar uma cópia, '
          'exporte os dados antes.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('delete-account'),
          style: OutlinedButton.styleFrom(
            foregroundColor: scheme.error,
            side: BorderSide(color: scheme.error),
          ),
          onPressed: () => _start(context),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Excluir minha conta'),
        ),
      ],
    );
  }
}

/// Confirmação: explica o que acontece, pede o "entendo" e um motivo
/// opcional. Devolve o motivo (pode ser vazio) ou `null` se cancelar.
class _ConfirmDeletionDialog extends StatefulWidget {
  const _ConfirmDeletionDialog();

  @override
  State<_ConfirmDeletionDialog> createState() => _ConfirmDeletionDialogState();
}

class _ConfirmDeletionDialogState extends State<_ConfirmDeletionDialog> {
  final _reason = TextEditingController();
  bool _understood = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
      title: const Text('Excluir a conta?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vamos apagar a sua conta e todos os seus dados em até '
              '$accountDeletionDays dias. Depois disso não dá para '
              'recuperar.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('delete-reason'),
              controller: _reason,
              maxLength: 300,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
            ),
            CheckboxListTile(
              key: const ValueKey('delete-understood'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _understood,
              onChanged: (v) => setState(() => _understood = v ?? false),
              title: const Text('Entendo que não dá para desfazer.'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('delete-confirm'),
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          onPressed: _understood
              ? () => Navigator.pop(context, _reason.text)
              : null,
          child: const Text('Pedir exclusão'),
        ),
      ],
    );
  }
}
