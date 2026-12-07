# Kit da Play Store — NewFitness

Tudo o que a Play Console pede, já preenchido em português. Os campos com
**[A PREENCHER]** dependem do dono do app.

## Passo a passo (quando a conta da Play Console existir)

1. **Chave própria** (uma vez só): rodar `.\tool\criar-chave-play-store.ps1`.
   Guardar a senha e uma cópia de `C:\dev\chaves\newfitness-upload.jks`.
2. **Publicar o site** (`firebase deploy --only hosting`, depois de preencher
   nome e e-mail na política). Endereços que a loja pede:
   - Política de privacidade: `https://newfitnessappbr.web.app/privacidade/`
   - Exclusão de conta: `https://newfitnessappbr.web.app/excluir-conta/`
3. **Gerar o pacote da loja**: `flutter build appbundle --release`
   → `build/app/outputs/bundle/release/app-release.aab`.
4. Na Play Console: criar o app, ativar a **Assinatura de apps do Google
   Play** (recomendado) e subir o `.aab` em **Teste interno** primeiro.
5. Preencher as seções abaixo (Ficha da loja, Segurança dos dados,
   Classificação, Público-alvo, Health Connect).
6. Contas novas de pessoa física precisam de **teste fechado com 12
   testadores por 14 dias** antes de liberar para todo mundo.

> Celulares que têm o APK de teste (chave de debug) precisam desinstalar uma
> vez antes de instalar a versão da loja.

---

## Ficha da loja

**Nome do app** (até 30): `NewFitness: Treino e Personal`

**Descrição curta** (até 80):
`Registre seus treinos, veja sua evolução e fale com seu personal e nutri.`

**Descrição completa** (até 4000):

```
O NewFitness é o app de treino feito para quem treina com acompanhamento — ou sozinho.

💪 TREINO NA MÃO
• Siga o treino que seu personal montou, dia por dia
• Registre carga, repetições e descanso de cada série
• Cronômetro de descanso automático e aviso quando acabar
• Sugestão de carga para a próxima vez, já arredondada para as anilhas
• Aquecimento, bi-set, séries por tempo e calculadora de anilhas

📈 SUA EVOLUÇÃO
• Quanto peso você moveu em cada treino, comparado com você mesmo
• Recordes pessoais e 1RM estimado
• Mapa dos músculos que você mais treinou
• Meta semanal e conquistas
• Fotos e avaliações do corpo

👟 BIBLIOTECA DE EXERCÍCIOS
• Mais de 120 exercícios com vídeo, passo a passo, erros comuns e cuidados
• Filtros por grupo muscular e equipamento
• Troca de exercício por um parecido, com o motivo

🤝 PERSONAL E NUTRICIONISTA
• Seu personal monta e ajusta seu plano pelo próprio app
• Painel para o profissional acompanhar quem precisa de atenção
• Nutricionista acompanha suas refeições

🔒 SEUS DADOS SÃO SEUS
• Baixe uma cópia dos seus dados quando quiser
• Importe seu histórico do Hevy ou do Strong
• Exclua sua conta direto no app

Integra com o Health Connect para salvar seus treinos e seu peso.

Atenção: o app não substitui a orientação de um profissional de educação física ou de saúde.
```

> "Baixe uma cópia dos seus dados", a IA e a mensalidade só funcionam com o
> plano Blaze ativo e as functions publicadas. Sem isso, tirar essas linhas
> da descrição antes de publicar.

**Categoria:** Saúde e fitness
**E-mail de contato:** [A PREENCHER]
**Site:** `https://newfitnessappbr.web.app`

**Imagens que a loja pede:**
- Ícone 512×512 (PNG) — usar o ícone do app em alta resolução.
- Imagem de destaque 1024×500 — [A FAZER].
- 2 a 8 capturas de tela do celular (proporção 9:16). Sugestão de telas:
  início do aluno, treino em andamento, progresso (kg), biblioteca,
  mapa muscular, painel do personal.

---

## Segurança dos dados (Data safety)

**O app coleta ou compartilha dados?** Sim.
**Os dados são criptografados em trânsito?** Sim (Firebase usa HTTPS).
**O usuário pode pedir a exclusão?** Sim — no app e pelo link de exclusão.

| Tipo de dado | Coletado | Compartilhado | Para quê | Opcional? |
|---|---|---|---|---|
| Nome | Sim | Não | Funcionalidade do app, gestão da conta | Não |
| E-mail | Sim | Não | Gestão da conta | Não |
| ID do usuário | Sim | Não | Funcionalidade do app | Não |
| Saúde (PAR-Q, peso, altura) | Sim | Não | Funcionalidade do app | Sim |
| Fitness (treinos) | Sim | Não | Funcionalidade do app | Não |
| Fotos | Sim | Não | Funcionalidade do app | Sim |
| Mensagens no app (apoio) | Sim | Não | Funcionalidade do app | Sim |
| Histórico de compras | Sim | Não | Funcionalidade do app | Sim |
| Registros de falhas e diagnósticos | Sim | Não | Análise (corrigir erros) | Não |

Observações:
- "Compartilhado" = Não, porque Firebase e Mercado Pago agem como
  prestadores de serviço do app (a Play não conta isso como compartilhar).
- Os dados do aluno ficam visíveis para o personal/nutricionista que ele
  vinculou — isso é parte da função do app, dito na política.
- Dados de cartão **não** passam pelo app (ficam no Mercado Pago).

---

## Classificação de conteúdo

Questionário IARC: categoria **Referência, notícias ou educação / Utilitário**.
Sem violência, sexo, drogas, jogos de azar. Há **troca de mensagens entre
usuários** (aluno ↔ profissional/apoio) — responder "Sim" nessa pergunta.
Resultado esperado: **Livre**.

## Público-alvo

Faixa etária: **18 anos ou mais** (o app trata de dados de saúde e
pagamento). Não é direcionado a crianças.

## Health Connect

A Play pede um formulário para quem usa Health Connect. Permissões usadas:
- `WRITE_EXERCISE` — salvar os treinos finalizados.
- `READ_WEIGHT` / `WRITE_WEIGHT` — ler e registrar o peso.

Justificativa: "O usuário liga a integração em Perfil > Integrações para
salvar os treinos e o peso no Health Connect e atualizar o peso do perfil."

## Outras declarações

- **Anúncios:** o app não tem anúncios.
- **Alarmes exatos** (`SCHEDULE_EXACT_ALARM`): usado para os lembretes de
  treino e o fim do descanso. No Android 14+ o usuário autoriza nas
  configurações; não precisa de formulário (só `USE_EXACT_ALARM` precisa).
- **Acesso ao app para revisão:** a Google pede uma conta de teste
  (e-mail + senha) para o revisor entrar. Criar uma conta só para isso —
  [A PREENCHER].
