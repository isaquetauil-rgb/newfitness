# Cria a chave própria do app para a Play Store (rodar UMA vez só).
#
# Uso (PowerShell, na pasta do projeto):
#   .\tool\criar-chave-play-store.ps1
#
# O que faz:
#   1. Cria o arquivo da chave em C:\dev\chaves\newfitness-upload.jks
#      (fora do projeto, nunca vai para o GitHub).
#   2. Cria android\key.properties apontando para ela (também fora do Git).
#   Depois disso, `flutter build appbundle` e `flutter build apk` já saem
#   assinados com a chave nova.
#
# MUITO IMPORTANTE:
#   - Guarde a senha e uma cópia do arquivo .jks num lugar seguro (pendrive,
#     Google Drive pessoal). Sem eles não dá para mandar atualizações do app.
#   - Celulares que instalaram o APK antigo (assinado com a chave de teste)
#     vão precisar desinstalar e instalar de novo, uma única vez.
#   - A senha é digitada só aqui, por você. Ela fica salva em
#     android\key.properties neste computador (é assim que o Flutter lê).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pasta = 'C:\dev\chaves'
$jks = Join-Path $pasta 'newfitness-upload.jks'
$props = Join-Path $root 'android\key.properties'
$alias = 'upload'

if (Test-Path $jks) {
  Write-Host "Já existe uma chave em $jks. Não vou criar outra para não perder a atual." -ForegroundColor Yellow
  exit 1
}

$keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
if (-not (Test-Path $keytool)) {
  $cmd = Get-Command keytool -ErrorAction SilentlyContinue
  if (-not $cmd) { Write-Host 'Não achei o keytool (vem com o Android Studio).' -ForegroundColor Red; exit 1 }
  $keytool = $cmd.Source
}

$s1 = Read-Host 'Escolha uma senha para a chave (mínimo 6 letras/números)' -AsSecureString
$s2 = Read-Host 'Repita a senha' -AsSecureString
$p1 = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s1))
$p2 = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s2))
if ($p1 -ne $p2) { Write-Host 'As senhas não são iguais.' -ForegroundColor Red; exit 1 }
if ($p1.Length -lt 6) { Write-Host 'Senha curta demais (mínimo 6).' -ForegroundColor Red; exit 1 }

New-Item -ItemType Directory -Force $pasta | Out-Null
& $keytool -genkeypair -v -keystore $jks -storetype PKCS12 -keyalg RSA -keysize 2048 `
  -validity 10000 -alias $alias -storepass $p1 -keypass $p1 `
  -dname 'CN=NewFitness, O=NewFitness, C=BR'
if ($LASTEXITCODE -ne 0) { Write-Host 'O keytool falhou.' -ForegroundColor Red; exit 1 }

$conteudo = @(
  "storePassword=$p1",
  "keyPassword=$p1",
  "keyAlias=$alias",
  "storeFile=$($jks -replace '\\','/')"
) -join "`n"
[IO.File]::WriteAllText($props, $conteudo + "`n", (New-Object Text.UTF8Encoding($false)))

Write-Host ''
Write-Host "Pronto! Chave criada em $jks" -ForegroundColor Green
Write-Host 'Agora faça uma cópia desse arquivo e anote a senha num lugar seguro.' -ForegroundColor Green
