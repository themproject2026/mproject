@echo off
setlocal
net session >nul 2>&1
if errorlevel 1 (
  echo Pedindo permissao de administrador...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "MM_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:MM_BAT); $i=$t.LastIndexOf('#==PS==#'); iex $t.Substring($i)"
echo.
pause
exit /b
#==PS==#
# Suspender Windows Update - pausa as atualizacoes por 365 dias (Defender continua atualizando)
$Dias = 365
$ErrorActionPreference = 'Continue'
$pasta = Split-Path -Parent $env:MM_BAT
$log   = Join-Path $pasta 'windows_update_log.txt'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
$ux = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
Log '===== SUSPENDER WINDOWS UPDATE ====='
try {
  if (-not (Test-Path $ux)) { New-Item -Path $ux -Force | Out-Null }
  $agora = (Get-Date).ToUniversalTime()
  $ini = $agora.ToString('yyyy-MM-ddTHH:mm:ssZ')
  $fim = $agora.AddDays($Dias).ToString('yyyy-MM-ddTHH:mm:ssZ')
  New-ItemProperty -Path $ux -Name 'FlightSettingsMaxPauseDays' -Value 3650 -PropertyType DWord -Force | Out-Null
  foreach ($n in 'PauseUpdatesStartTime','PauseFeatureUpdatesStartTime','PauseQualityUpdatesStartTime') { New-ItemProperty -Path $ux -Name $n -Value $ini -PropertyType String -Force | Out-Null }
  foreach ($n in 'PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime') { New-ItemProperty -Path $ux -Name $n -Value $fim -PropertyType String -Force | Out-Null }
  Log ("  [OK] atualizacoes pausadas ate {0} (hora local)" -f $agora.AddDays($Dias).ToLocalTime().ToString('dd/MM/yyyy HH:mm'))
  Log '  [OK] limite de pausa nas Configuracoes aumentado para 3650 dias (para poder estender por la tambem)'
  Log '  Confira em Configuracoes > Windows Update: deve aparecer "Atualizacoes pausadas ate ...".'
  Log '  As definicoes do antivirus (Defender) continuam atualizando normalmente.'
} catch { Log "  [ERRO] $($_.Exception.Message)" }
Log '===== fim ====='
