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
# Retomar Windows Update - tira a pausa e devolve o limite padrao (nao instala nada sozinho na hora)
$ErrorActionPreference = 'Continue'
$pasta = Split-Path -Parent $env:MM_BAT
$log   = Join-Path $pasta 'windows_update_log.txt'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
$ux = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
Log '===== RETOMAR WINDOWS UPDATE ====='
foreach ($n in 'PauseUpdatesStartTime','PauseUpdatesExpiryTime','PauseFeatureUpdatesStartTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesStartTime','PauseQualityUpdatesEndTime','FlightSettingsMaxPauseDays') {
  if (Get-ItemProperty -Path $ux -Name $n -ErrorAction SilentlyContinue) {
    try { Remove-ItemProperty -Path $ux -Name $n -ErrorAction Stop; Log "  [OK] removido $n" } catch { Log "  [ERRO] $n : $($_.Exception.Message)" }
  }
}
Log '  Windows Update voltou ao normal. Para atualizar agora: Configuracoes > Windows Update > Verificar se ha atualizacoes.'
Log '  Depois de atualizar e reiniciar, abra o Mini Meira e confira o status do motor (atualizar offsets se pedir).'
Log '===== fim ====='
