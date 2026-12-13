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
# Otimizar PC - desliga o que o Windows deixa rodando a toa em TODAS as contas
# (sua conta e as contas das sessoes do Mini Meira). Grava log e backup ao lado deste .bat.
$ErrorActionPreference = 'Continue'
$pasta  = Split-Path -Parent $env:MM_BAT
$log    = Join-Path $pasta 'otimizar_pc_log.txt'
$backup = Join-Path $pasta 'otimizar_pc_backup.json'

function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
function MemUsada { $o = Get-CimInstance Win32_OperatingSystem; [math]::Round(($o.TotalVisibleMemorySize - $o.FreePhysicalMemory)/1MB, 2) }
function Contas { Get-ChildItem Registry::HKEY_USERS | Where-Object { $_.PSChildName -match '^S-1-5-21-[\d-]+$' } | ForEach-Object { $_.PSChildName } }
function NomeConta($sid){ try { (New-Object System.Security.Principal.SecurityIdentifier($sid)).Translate([System.Security.Principal.NTAccount]).Value } catch { $sid } }

$global:bk = @()
if (Test-Path -LiteralPath $backup) { $global:bk = @(Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json) }

# guarda o valor original (uma vez so) para o Desfazer poder voltar
function Guardar($caminho, $nome){
  if ($global:bk | Where-Object { $_.Caminho -eq $caminho -and $_.Nome -eq $nome }) { return }
  $antes = $null; $tipo = $null
  $p = Get-ItemProperty -Path $caminho -Name $nome -ErrorAction SilentlyContinue
  if ($p) { $antes = $p.$nome; try { $tipo = (Get-Item -Path $caminho).GetValueKind($nome).ToString() } catch { $tipo = 'String' } }
  $global:bk += [pscustomobject]@{ Caminho = $caminho; Nome = $nome; Antes = $antes; Tipo = $tipo }
}
function Pol($caminho, $nome, $valor, $rotulo){
  try {
    Guardar $caminho $nome
    if (-not (Test-Path -Path $caminho)) { New-Item -Path $caminho -Force | Out-Null }
    New-ItemProperty -Path $caminho -Name $nome -Value $valor -PropertyType DWord -Force | Out-Null
    Log "  [OK] $rotulo"
  } catch { Log "  [ERRO] $rotulo : $($_.Exception.Message)" }
}
function TirarDaInicializacao($caminho, $nome, $rotulo){
  $p = Get-ItemProperty -Path $caminho -Name $nome -ErrorAction SilentlyContinue
  if (-not $p) { return }
  try {
    Guardar $caminho $nome
    Remove-ItemProperty -Path $caminho -Name $nome -ErrorAction Stop
    Log "  [OK] $rotulo nao abre mais sozinho"
  } catch { Log "  [ERRO] $rotulo : $($_.Exception.Message)" }
}

Log '===== OTIMIZAR PC: inicio ====='
Log ("Memoria em uso antes: {0} GB" -f (MemUsada))
$run = 'Software\Microsoft\Windows\CurrentVersion\Run'

Log '[1/5] Widgets (Windows 11) e Noticias e interesses (Windows 10): desligados no PC inteiro'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0 'politica Permitir widgets = nao'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 0 'politica Noticias e interesses (Windows 10) = desativado'

Log '[2/5] Edge escondido: sem pre-carregar no login e sem ficar rodando depois de fechar'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled'   0 'Edge: aumento de inicializacao desligado'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 0 'Edge: rodar em segundo plano desligado'

Log '[3/5] OneDrive: desligado em todas as contas (inclusive contas novas do Mini Meira)'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1 'politica OneDrive bloqueado'
foreach ($sid in Contas) { TirarDaInicializacao "Registry::HKEY_USERS\$sid\$run" 'OneDrive' ("OneDrive em " + (NomeConta $sid)) }
& reg.exe load 'HKU\MM_DEFAULT' "$env:SystemDrive\Users\Default\NTUSER.DAT" 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) {
  TirarDaInicializacao "Registry::HKEY_USERS\MM_DEFAULT\$run" 'OneDriveSetup' 'Instalador do OneDrive em contas novas'
  [gc]::Collect(); Start-Sleep -Milliseconds 500
  & reg.exe unload 'HKU\MM_DEFAULT' 2>$null | Out-Null
} else { Log '  [AVISO] nao consegui abrir o perfil padrao (contas novas); o bloqueio por politica ja cobre' }

Log '[4/5] Vincular ao Celular e CrossDevice: desligado'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableMmx' 0 'politica ligar PC ao celular = nao'
Pol 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableCdp' 0 'politica continuar experiencias entre dispositivos = nao'
Pol 'HKLM:\SOFTWARE\Microsoft\PolicyManager\default\Connectivity\DisableCrossDeviceResume' 'value' 1 'Retomar do celular desligado (PC inteiro)'
foreach ($sid in Contas) {
  Pol "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration" 'IsResumeAllowed' 0 ("Retomar do celular desligado em " + (NomeConta $sid))
}
Get-Process -Name 'PhoneExperienceHost','CrossDeviceService','CrossDeviceResume' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
foreach ($pk in @('Microsoft.YourPhone','MicrosoftWindows.CrossDevice')) {
  $lst = @(Get-AppxPackage -AllUsers -Name $pk -ErrorAction SilentlyContinue)
  if ($lst.Count -eq 0) { Log "  $pk ja nao esta instalado" }
  foreach ($a in $lst) {
    try { Remove-AppxPackage -Package $a.PackageFullName -AllUsers -ErrorAction Stop; Log "  [OK] removido $($a.Name)" }
    catch { Log "  [ERRO] remover $pk : $($_.Exception.Message)" }
  }
  Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $pk } | ForEach-Object {
    try { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction Stop | Out-Null; Log "  [OK] $pk nao vem mais em contas novas" }
    catch { Log "  [ERRO] tirar $pk das contas novas : $($_.Exception.Message)" }
  }
}

Log '[5/5] Discord: nao abre mais sozinho com o Windows'
foreach ($sid in Contas) { TirarDaInicializacao "Registry::HKEY_USERS\$sid\$run" 'Discord' ("Discord em " + (NomeConta $sid)) }

ConvertTo-Json -InputObject @($global:bk) -Depth 3 | Set-Content -LiteralPath $backup -Encoding UTF8
Log ("Backup do estado original: " + $backup)

Log 'Fechando agora o que ja esta rodando (o jogo, o MProject e o Mini Meira nao sao tocados)...'
$fechar = 'WidgetBoard','WidgetService','MicrosoftStartFeedProvider','OneDrive','OneDrive.Sync.Service','FileCoAuth'
foreach ($n in $fechar) {
  $ps = @(Get-Process -Name $n -ErrorAction SilentlyContinue)
  if ($ps.Count -gt 0) { $ps | Stop-Process -Force -ErrorAction SilentlyContinue; Log "  fechado: $n ($($ps.Count))" }
}
Start-Sleep -Seconds 3
Log ("Memoria em uso depois: {0} GB" -f (MemUsada))
Log 'O Edge escondido so some depois de reiniciar o PC (ou sair e entrar de novo nas contas).'
Log '===== OTIMIZAR PC: fim ====='
