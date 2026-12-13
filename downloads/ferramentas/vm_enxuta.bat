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
# BAT 09 - VM enxuta: para VMs que so rodam o jogo e o MProject.
# Cala o Defender, desliga o Windows Search, Noticias e interesses/Widgets, telemetria e apps em segundo plano.
# NAO use no PC principal (fica sem antivirus). Grava log e backup ao lado deste .bat (o BAT 09 - Reversao usa o backup).
$ErrorActionPreference = 'Continue'
$pasta  = Split-Path -Parent $env:MM_BAT
$log    = Join-Path $pasta 'vm_enxuta_log.txt'
$backup = Join-Path $pasta 'vm_enxuta_backup.json'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
function MemUsada { $o = Get-CimInstance Win32_OperatingSystem; [math]::Round(($o.TotalVisibleMemorySize - $o.FreePhysicalMemory)/1MB, 2) }

$global:bk = [ordered]@{ Registro = @(); Tarefas = @(); Defender = $null; Exclusoes = @() }
if (Test-Path -LiteralPath $backup) {
  $v = Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json
  $global:bk.Registro = @($v.Registro); $global:bk.Tarefas = @($v.Tarefas); $global:bk.Defender = $v.Defender; $global:bk.Exclusoes = @($v.Exclusoes)
}
function Guardar($caminho, $nome){
  if ($global:bk.Registro | Where-Object { $_.Caminho -eq $caminho -and $_.Nome -eq $nome }) { return }
  $antes = $null; $tipo = $null
  $p = Get-ItemProperty -Path $caminho -Name $nome -ErrorAction SilentlyContinue
  if ($p) { $antes = $p.$nome; try { $tipo = (Get-Item -Path $caminho).GetValueKind($nome).ToString() } catch { $tipo = 'DWord' } }
  $global:bk.Registro += [pscustomobject]@{ Caminho = $caminho; Nome = $nome; Antes = $antes; Tipo = $tipo }
}
function Pol($caminho, $nome, $valor, $rotulo){
  try {
    Guardar $caminho $nome
    if (-not (Test-Path -Path $caminho)) { New-Item -Path $caminho -Force | Out-Null }
    New-ItemProperty -Path $caminho -Name $nome -Value $valor -PropertyType DWord -Force | Out-Null
    Log "  [OK] $rotulo"
  } catch { Log "  [ERRO] $rotulo : $($_.Exception.Message)" }
}
function DesligarServico($nome, $rotulo){
  $s = Get-Service -Name $nome -ErrorAction SilentlyContinue
  if (-not $s) { Log "  $rotulo nao existe neste Windows"; return }
  Pol "HKLM:\SYSTEM\CurrentControlSet\Services\$nome" 'Start' 4 "$rotulo desativado (nao inicia mais)"
  try { Stop-Service -Name $nome -Force -ErrorAction Stop; Log "  [OK] $rotulo parado agora" } catch { Log "  [AVISO] $rotulo para de vez depois de reiniciar" }
}

Log '===== BAT 09 - VM ENXUTA: inicio ====='
Log ("Memoria em uso antes: {0} GB" -f (MemUsada))

Log '[1/5] Defender: sem protecao em tempo real, sem nuvem, sem varredura agendada e com os discos excluidos'
$mp = $null
try { $mp = Get-MpPreference -ErrorAction Stop } catch { Log '  [AVISO] Defender nao responde (ja desligado ou outro antivirus)' }
if ($mp) {
  $st = $null; try { $st = Get-MpComputerStatus -ErrorAction Stop } catch {}
  if ($st -and $st.IsTamperProtected) {
    Log '  [ATENCAO] A Protecao contra adulteracao esta LIGADA: o Windows desfaz as mudancas do Defender.'
    Log '            Abra Seguranca do Windows > Protecao contra virus e ameacas > Gerenciar configuracoes,'
    Log '            desligue "Protecao contra adulteracao" e rode este BAT de novo.'
  }
  if (-not $global:bk.Defender) {
    $global:bk.Defender = [pscustomobject]@{ TempoReal = [bool]$mp.DisableRealtimeMonitoring; Nuvem = [int]$mp.MAPSReporting; Amostras = [int]$mp.SubmitSamplesConsent }
  }
  try { Set-MpPreference -DisableRealtimeMonitoring $true -MAPSReporting 0 -SubmitSamplesConsent 2 -ErrorAction Stop; Log '  [OK] tempo real, nuvem e envio de amostras desligados' }
  catch { Log "  [ERRO] Set-MpPreference : $($_.Exception.Message)" }
  $discos = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { $_.DeviceID + '\' })
  $ja = @($mp.ExclusionPath)
  foreach ($d in $discos) {
    if ($ja -contains $d) { Log "  disco $d ja estava excluido"; continue }
    try { Add-MpPreference -ExclusionPath $d -ErrorAction Stop; $global:bk.Exclusoes += $d; Log "  [OK] disco $d excluido da verificacao" }
    catch { Log "  [ERRO] excluir $d : $($_.Exception.Message)" }
  }
}
$rtp = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'
Pol $rtp 'DisableRealtimeMonitoring' 1 'politica: tempo real desligado'
Pol $rtp 'DisableBehaviorMonitoring' 1 'politica: monitorar comportamento desligado'
Pol $rtp 'DisableOnAccessProtection' 1 'politica: verificar ao abrir arquivo desligado'
Pol $rtp 'DisableScanOnRealtimeEnable' 1 'politica: varredura ao religar desligada'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' 'SpynetReporting' 0 'politica: protecao na nuvem desligada'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' 'SubmitSamplesConsent' 2 'politica: envio de amostras desligado'
foreach ($t in @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue)) {
  if (-not ($global:bk.Tarefas | Where-Object { $_.Nome -eq $t.TaskName })) {
    $global:bk.Tarefas += [pscustomobject]@{ Caminho = $t.TaskPath; Nome = $t.TaskName; Ligada = ($t.State -ne 'Disabled') }
  }
  try { Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null; Log "  [OK] tarefa agendada desligada: $($t.TaskName)" }
  catch { Log "  [ERRO] tarefa $($t.TaskName) : $($_.Exception.Message)" }
}

Log '[2/5] Windows Search (indexador da busca): desligado'
DesligarServico 'WSearch' 'Windows Search'

Log '[3/5] Noticias e interesses (Windows 10) e Widgets (Windows 11): desligados'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 0 'politica: Noticias e interesses = desativado'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0 'politica: Widgets = nao'

Log '[4/5] Telemetria (dados de uso para a Microsoft): desligada'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0 'politica: telemetria no minimo'
DesligarServico 'DiagTrack' 'Servico de telemetria (DiagTrack)'

Log '[5/5] Apps da Loja rodando em segundo plano: desligados'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground' 2 'politica: apps em segundo plano = negado'

ConvertTo-Json -InputObject $global:bk -Depth 4 | Set-Content -LiteralPath $backup -Encoding UTF8
Log ("Backup do estado original: " + $backup)
Start-Sleep -Seconds 2
Log ("Memoria em uso depois: {0} GB" -f (MemUsada))
Log 'REINICIE a VM para tudo valer (Noticias e interesses e o Defender so somem de vez depois de reiniciar).'
Log '===== BAT 09 - VM ENXUTA: fim ====='
