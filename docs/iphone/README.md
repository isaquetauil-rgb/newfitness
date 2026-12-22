# NewFitness no iPhone

O app é Flutter: **o mesmo código** vira app de Android e de iPhone. Não
precisa trocar de linguagem. O que muda é **onde** o app de iPhone é
montado: a Apple só deixa montar num **Mac** (com o Xcode).

## Checklist rápido para o dia do Mac

Antes de começar, tenha à mão: o Mac ligado na internet, uns **50 GB
livres**, o **iPhone** (iOS 15 ou mais novo), um **cabo** e o seu
**Apple ID**. A senha você digita, e no fim é só sair da conta, porque o
Mac é emprestado.

1. Conferir o macOS: menu da maçã > Sobre Este Mac. O Xcode atual pede um
   macOS recente.
2. Instalar o **Xcode** pela App Store. Depois, no Terminal:
   `sudo xcodebuild -license accept` e `xcodebuild -runFirstLaunch`.
3. Instalar o **Homebrew** (site brew.sh), e depois `brew install cocoapods`.
4. Instalar o **Flutter 3.47.9**, a mesma versão do Windows, e rodar
   `flutter doctor` até a parte de iOS ficar verde.
5. `git clone https://github.com/isaquetauil-rgb/newfitness.git`,
   `cd newfitness`, `flutter pub get`, `cd ios`, `pod install`, `cd ..`.
   O `Podfile` é criado na primeira montagem, se ainda não existir.
6. Seguir o **Caminho A** abaixo, a partir do passo 3.

Ao abrir pela primeira vez, contas antigas veem uma vez a tela de aceite
dos Termos e da Política. Isso é normal.

## O que já está pronto no projeto

- Pasta `ios/` com o app configurado (Bundle ID `com.newfitness.newfitness`,
  iOS 15 ou mais novo).
- App de iPhone **já cadastrado no Firebase** (`lib/firebase_options.dart`).
- Textos das permissões em português (câmera, galeria, microfone, Apple
  Saúde) no `ios/Runner/Info.plist`.
- `codemagic.yaml` para montar o app num Mac na nuvem e mandar para o
  TestFlight.

## Caminho A — Mac emprestado (grátis, 1 iPhone, dura 7 dias)

1. No Mac: instalar o **Xcode** (App Store) e o **Flutter**.
2. Baixar o projeto do GitHub e rodar `flutter pub get` e depois
   `cd ios && pod install`.
3. Abrir `ios/Runner.xcworkspace` no Xcode → Runner → *Signing &
   Capabilities* → entrar com o **Apple ID** (conta grátis) em *Team*.
   - Se o Xcode reclamar do Bundle ID, trocar para algo único, por exemplo
     `com.seunome.newfitness`.
   - Se reclamar do **HealthKit** (Apple Saúde), remover essa capability só
     para o teste.
4. Ligar o iPhone no cabo, liberar o *Modo de desenvolvedor* (Ajustes >
   Privacidade e Segurança) e rodar `flutter run --release`.
5. No iPhone: Ajustes > Geral > VPN e Gerenciamento de Dispositivos →
   confiar no seu Apple ID.

Com conta grátis o app **para de abrir depois de 7 dias** (é só rodar de
novo).

## Caminho B — Codemagic + TestFlight (precisa da conta Apple paga)

1. Assinar o **Apple Developer Program** (US$ 99 por ano).
2. No **App Store Connect**: criar o app com o Bundle ID
   `com.newfitness.newfitness` e criar uma **chave de API** (Usuários e
   Acesso > Integrações).
3. No **Codemagic** (plano grátis tem 500 minutos de Mac por mês):
   conectar o GitHub, cadastrar a chave com o nome `newfitness_asc` e
   colocar o número do app em `APP_STORE_APP_ID` no `codemagic.yaml`.
4. Apertar *Start new build* no workflow **iPhone → TestFlight**.
5. Convidar os testadores no TestFlight: eles instalam o app **TestFlight**
   no iPhone e recebem o NewFitness sem cabo (cada build vale 90 dias).

## Pontos de atenção antes da App Store

- **Pagamento:** a Apple exige que assinaturas de recursos digitais sejam
  vendidas pela compra dentro do app da Apple. Serviço feito por uma pessoa
  real (personal/nutri) costuma ser aceito por fora, mas isso precisa ser
  conferido na revisão. Enquanto isso, o mais seguro é não mostrar o botão
  de pagamento do Mercado Pago no iPhone.
- **Exclusão de conta:** a Apple também exige, e o app já tem.
- **Notificações e Apple Saúde:** testar no aparelho real (não funcionam
  igual no simulador).
- **Login social:** se um dia entrar login com Google, a Apple exige também
  o "Entrar com a Apple".
