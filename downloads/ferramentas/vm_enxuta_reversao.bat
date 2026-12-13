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
# BAT 09 - Reversao: volta o que o VM enxuta mudou, usando o backup que ele gravou.
$ErrorActionPreference = 'Continue'
$pasta  = Split-Path -Parent $env:MM_BAT
$log    = Join-Path $pasta 'vm_enxuta_log.txt'
$backup = Join-Path $pasta 'vm_enxuta_backup.json'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
function MemUsada { $o = Get-CimInstance Win32_OperatingSystem; [math]::Round(($o.TotalVisibleMemorySize - $o.FreePhysicalMemory)/1MB, 2) }

Log '===== BAT 09 - REVERSAO: inicio ====='
if (-not (Test-Path -LiteralPath $backup)) { Log "[ERRO] nao achei $backup (ele fica na mesma pasta do BAT 09 - VM enxuta)."; return }
$bk = Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json
foreach ($e in @($bk.Registro)) {
  try {
    if ($null -eq $e.Antes) {
      Remove-ItemProperty -Path $e.Caminho -Name $e.Nome -ErrorAction SilentlyContinue
      Log "  [OK] removido: $($e.Caminho) -> $($e.Nome)"
    } else {
      if (-not (Test-Path -Path $e.Caminho)) { New-Item -Path $e.Caminho -Force | Out-Null }
      $tipo = if ($e.Tipo) { $e.Tipo } else { 'DWord' }
      New-ItemProperty -Path $e.Caminho -Name $e.Nome -Value $e.Antes -PropertyType $tipo -Force | Out-Null
      Log "  [OK] restaurado: $($e.Caminho) -> $($e.Nome)"
    }
  } catch { Log "  [ERRO] $($e.Caminho) -> $($e.Nome) : $($_.Exception.Message)" }
}
foreach ($t in @($bk.Tarefas)) {
  if (-not $t.Ligada) { continue }
  try { Enable-ScheduledTask -TaskPath $t.Caminho -TaskName $t.Nome -ErrorAction Stop | Out-Null; Log "  [OK] tarefa agendada religada: $($t.Nome)" }
  catch { Log "  [ERRO] tarefa $($t.Nome) : $($_.Exception.Message)" }
}
foreach ($d in @($bk.Exclusoes)) {
  try { Remove-MpPreference -ExclusionPath $d -ErrorAction Stop; Log "  [OK] disco $d volta a ser verificado" }
  catch { Log "  [ERRO] exclusao $d : $($_.Exception.Message)" }
}
if ($bk.Defender) {
  try {
    Set-MpPreference -DisableRealtimeMonitoring ([bool]$bk.Defender.TempoReal) -MAPSReporting ([int]$bk.Defender.Nuvem) -SubmitSamplesConsent ([int]$bk.Defender.Amostras) -ErrorAction Stop
    Log '  [OK] Defender: tempo real, nuvem e envio de amostras como eram antes'
  } catch { Log "  [ERRO] Defender : $($_.Exception.Message)" }
}
foreach ($n in 'WSearch','DiagTrack') {
  $s = Get-Service -Name $n -ErrorAction SilentlyContinue
  if ($s -and $s.StartType -ne 'Disabled') { try { Start-Service -Name $n -ErrorAction Stop; Log "  [OK] $n iniciado" } catch { Log "  [AVISO] $n inicia depois de reiniciar" } }
}
Rename-Item -LiteralPath $backup -NewName ('vm_enxuta_backup_usado_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.json') -ErrorAction SilentlyContinue
Log 'Se a Protecao contra adulteracao foi desligada a mao, religue em Seguranca do Windows.'
Log 'Reinicie a VM para tudo voltar ao normal.'
Log '===== BAT 09 - REVERSAO: fim ====='
