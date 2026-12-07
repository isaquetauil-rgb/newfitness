/// Pedido de exclusão de conta. Lógica pura: sem Flutter e sem Firebase.
///
/// Sem as Cloud Functions publicadas, o app não pode apagar um perfil
/// sozinho (as regras não deixam). O pedido vai pelo canal de apoio, como
/// uma mensagem que começa com [accountDeletionMarker]; o admin vê o pedido
/// destacado no painel e roda `tool/excluir_conta.js`, que apaga tudo.
library;

/// Começo fixo da mensagem: é como o painel do admin reconhece o pedido.
const String accountDeletionMarker = '[PEDIDO DE EXCLUSÃO DE CONTA]';

/// Prazo informado ao usuário (o mesmo da política de privacidade).
const int accountDeletionDays = 15;

/// Texto do pedido, enviado pelo canal de apoio (até 1000 caracteres).
String accountDeletionRequestText({required String email, String reason = ''}) {
  final cleanReason = reason.trim().replaceAll(RegExp(r'\s+'), ' ');
  final text =
      '$accountDeletionMarker Quero excluir minha conta e todos os meus '
      'dados do NewFitness. Conta: $email.'
      '${cleanReason.isEmpty ? '' : ' Motivo: $cleanReason'}';
  return text.length <= 1000 ? text : '${text.substring(0, 999)}…';
}

/// A mensagem (ou o resumo da conversa) é um pedido de exclusão?
bool isAccountDeletionRequest(String text) =>
    text.trimLeft().startsWith(accountDeletionMarker);
