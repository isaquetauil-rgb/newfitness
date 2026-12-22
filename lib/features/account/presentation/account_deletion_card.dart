import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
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

/// Como terminou a exclusão.
enum AccountDeletionOutcome {
  /// Conta e dados apagados agora (Cloud Function `deleteMyAccount`).
  deleted,

  /// A Function ainda não está no ar: foi enviado o pedido pelo canal de
  /// apoio, como antes.
  requested,
}

/// Exclui a conta. Recebe a senha digitada (o login é refeito antes, por
/// segurança) e o motivo (só vai no pedido de reserva).
typedef AccountDeleter = Future<AccountDeletionOutcome> Function(
  UserProfile profile,
  String password,
  String reason,
);

/// Erro mostrado ao usuário (senha errada, sem internet...).
class AccountDeletionError implements Exception {
  const AccountDeletionError(this.message);
  final String message;
}

/// Padrão: refaz o login com a senha e chama `deleteMyAccount`, que apaga
/// tudo no servidor. Se a Function ainda não foi publicada, cai no pedido
/// pelo canal de apoio ([fallback]).
Future<AccountDeletionOutcome> deleteAccountNow(
  UserProfile profile,
  String password,
  String reason, {
  AccountDeletionRequester fallback = sendAccountDeletionRequest,
}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.email == null) {
    throw const AccountDeletionError('Entre na sua conta de novo.');
  }
  try {
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
  } on FirebaseAuthException catch (e) {
    throw AccountDeletionError(switch (e.code) {
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' => 'Senha incorreta.',
      'too-many-requests' => 'Muitas tentativas. Espere um pouco.',
      'network-request-failed' => 'Sem internet. Tente de novo.',
      _ => 'Não foi possível confirmar a senha.',
    });
  }
  try {
    await FirebaseFunctions.instance
        .httpsCallable(
          'deleteMyAccount',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
        )
        .call(const {'confirm': 'EXCLUIR'});
    await FirebaseAuth.instance.signOut();
    return AccountDeletionOutcome.deleted;
  } on FirebaseFunctionsException catch (e) {
    if (e.code == 'not-found' || e.code == 'unimplemented') {
      await fallback(profile, reason);
      return AccountDeletionOutcome.requested;
    }
    throw AccountDeletionError(
      e.code == 'failed-precondition' || e.code == 'permission-denied'
          ? (e.message ?? 'Não foi possível excluir a conta.')
          : 'Não foi possível excluir a conta. Tente de novo.',
    );
  }
}

/// Bloco "Excluir minha conta" (Perfil > Privacidade). Exigido pelas lojas.
class AccountDeletionCard extends StatelessWidget {
  const AccountDeletionCard({super.key, this.requester, this.deleter});

  /// Para testes: troca o envio do pedido (reserva, sem a Function).
  final AccountDeletionRequester? requester;

  /// Para testes: troca a exclusão inteira.
  final AccountDeleter? deleter;

  Future<void> _start(BuildContext context) async {
    final profile = context.read<AuthProvider>().profile;
    if (profile == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final answer = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _ConfirmDeletionDialog(),
    );
    if (answer == null) return;
    final (password, reason) = answer;
    final delete =
        deleter ??
        (UserProfile p, String pass, String why) => deleteAccountNow(
          p,
          pass,
          why,
          fallback: requester ?? sendAccountDeletionRequest,
        );
    try {
      final outcome = await delete(profile, password, reason);
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            outcome == AccountDeletionOutcome.deleted
                ? 'Sua conta e todos os seus dados foram apagados.'
                : 'Pedido enviado. A equipe confirma pelo canal de apoio e '
                      'apaga a conta em até $accountDeletionDays dias.',
          ),
        ),
      );
    } on AccountDeletionError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível excluir a conta. Verifique a conexão e tente '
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

/// Confirmação: explica o que acontece, pede a senha, o "entendo" e um
/// motivo opcional. Devolve (senha, motivo) ou `null` se cancelar.
class _ConfirmDeletionDialog extends StatefulWidget {
  const _ConfirmDeletionDialog();

  @override
  State<_ConfirmDeletionDialog> createState() => _ConfirmDeletionDialogState();
}

class _ConfirmDeletionDialogState extends State<_ConfirmDeletionDialog> {
  final _reason = TextEditingController();
  final _password = TextEditingController();
  bool _understood = false;

  @override
  void dispose() {
    _reason.dispose();
    _password.dispose();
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
              'Sua conta e todos os seus dados (treinos, fotos, refeições, '
              'avaliações e conversas) serão apagados. Não dá para '
              'recuperar.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('delete-password'),
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Sua senha',
                helperText: 'Por segurança, confirme que é você.',
              ),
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
          onPressed: _understood && _password.text.isNotEmpty
              ? () => Navigator.pop(context, (_password.text, _reason.text))
              : null,
          child: const Text('Excluir conta'),
        ),
      ],
    );
  }
}
