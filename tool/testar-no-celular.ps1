# Roda o app direto no celular conectado por USB (sem gerar APK).
#
# Uso (PowerShell, na pasta do projeto):
#   .\tool\testar-no-celular.ps1            -> Firebase REAL (sua conta de verdade)
#   .\tool\testar-no-celular.ps1 -Local     -> Firebase LOCAL (contas de teste,
#                                              nada vai para a base real)
#
# No modo -Local, os emuladores do Firebase rodam neste computador e o celular
# chega neles pelo próprio cabo USB (adb reverse), sem precisar de Wi-Fi.
# Contas de teste: aluno@teste.local, bia@teste.local, personal@teste.local
# e nutri@teste.local (senha no firestore-tests/seed-local.js).
param([switch]$Local)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
Set-Location $root

# 1. Celular conectado e autorizado?
& $adb start-server | Out-Null
$devices = & $adb devices | Select-String -Pattern "`tdevice$"
if (-not $devices) {
  $pending = & $adb devices | Select-String -Pattern "`tunauthorized$"
  if ($pending) {
    Write-Host 'Celular encontrado, mas sem autorização: desbloqueie a tela e toque em "Permitir" na pergunta de depuração USB.' -ForegroundColor Yellow
  } else {
    Write-Host 'Nenhum celular encontrado. Confira o cabo, a "Depuração USB" ligada e o modo "Transferência de arquivos".' -ForegroundColor Yellow
  }
  exit 1
}
$serial = ($devices[0].ToString() -split "`t")[0]
$model = (& $adb -s $serial shell getprop ro.product.model).Trim()
$sdk = (& $adb -s $serial shell getprop ro.build.version.sdk).Trim()
Write-Host "Celular: $model (Android API $sdk), id $serial" -ForegroundColor Green
if ([int]$sdk -lt 26) {
  Write-Host 'Este celular é mais antigo que o Android 8.0 (API 26): o app não instala nele.' -ForegroundColor Red
  exit 1
}

$defines = @()
if ($Local) {
  # 2. Emuladores do Firebase (janela separada) + contas de teste.
  $env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
  Start-Process -FilePath 'firebase.cmd' -ArgumentList 'emulators:start --only auth,firestore,storage --project newfitnessappbr' -WorkingDirectory $root
  Write-Host 'Esperando os emuladores do Firebase...'
  for ($i = 0; $i -lt 60; $i++) {
    try { Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8080' -TimeoutSec 2 | Out-Null; break } catch { Start-Sleep -Seconds 2 }
  }
  Push-Location (Join-Path $root 'firestore-tests')
  node seed-local.js
  Pop-Location
  # 3. O celular enxerga as portas do computador pelo cabo.
  foreach ($port in 8080, 9099, 9199, 5001) { & $adb -s $serial reverse "tcp:$port" "tcp:$port" | Out-Null }
  $defines = @('--dart-define=USE_LOCAL_FIREBASE=true', '--dart-define=LOCAL_FIREBASE_HOST=127.0.0.1')
}

# 4. Compila e abre o app no celular (modo debug, com recarga rápida: tecla r).
flutter run -d $serial @defines
