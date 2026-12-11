@echo off
setlocal
title Nova identidade da VM (MProject)
REM ============================================================
REM  Rodar DENTRO de uma VM recem-clonada (VMware). Gera:
REM   - MachineGuid novo (ID do Windows que programas e jogos leem)
REM   - nome de computador novo
REM   - ID novo do Windows Update
REM   - (opcional) nome novo da conta de usuario atual
REM   - numero de serie novo do volume C: (VolumeID da Microsoft/Sysinternals,
REM     Volumeid64.exe na mesma pasta deste BAT ou na pasta compartilhada;
REM     se nao achar, baixa sozinho do site da Microsoft)
REM     Download manual: https://learn.microsoft.com/sysinternals/downloads/volumeid
REM  Nao roda fora de VM do VMware (protege o PC principal).
REM  Grava log em C:\Users\Public\nova_identidade_log.txt
REM ============================================================

net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

set "NI_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:NI_BAT); $i=$t.LastIndexOf('#==PS==#'); iex $t.Substring($i)"
echo.
pause
exit /b

#==PS==#
$ErrorActionPreference = 'Continue'
$log = 'C:\Users\Public\nova_identidade_log.txt'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }

$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.Manufacturer -notmatch 'VMware') {
  Write-Host ''
  Write-Host ('  PARADO: este PC nao e uma VM do VMware (fabricante: ' + $cs.Manufacturer + ').')
  Write-Host '  Este BAT so deve rodar dentro de uma VM clonada. Nada foi alterado.'
  return
}

$cripto = 'HKLM:\SOFTWARE\Microsoft\Cryptography'
$guidAntes = (Get-ItemProperty -Path $cripto -Name MachineGuid).MachineGuid
$nomeAntes = $env:COMPUTERNAME

Write-Host ''
Write-Host '=========================================================='
Write-Host '  Nova identidade da VM'
Write-Host '=========================================================='
Write-Host ('  Nome atual ........: ' + $nomeAntes)
Write-Host ('  MachineGuid atual .: ' + $guidAntes)
Write-Host ''
$nome = Read-Host '  Nome novo do computador (Enter = aleatorio, ex.: MP-VM2)'
if ([string]::IsNullOrWhiteSpace($nome)) {
  $nome = 'DESKTOP-' + (-join ((48..57) + (65..90) | Get-Random -Count 7 | ForEach-Object { [char]$_ }))
}
$nome = $nome.Trim().ToUpper()
if ($nome -notmatch '^[A-Z0-9-]{1,15}$') {
  Write-Host '  Nome invalido: use so letras, numeros e hifen, ate 15 caracteres. Nada foi alterado.'
  return
}
$usuarioAntes = $env:USERNAME
$usuario = Read-Host ('  Nome novo da conta de usuario (atual: ' + $usuarioAntes + '; Enter = manter)')
$usuario = $usuario.Trim()
if ($usuario -and $usuario -notmatch '^[A-Za-z0-9._-]{1,20}$') {
  Write-Host '  Nome de usuario invalido: use letras, numeros, ponto, hifen ou _, ate 20 caracteres. Nada foi alterado.'
  return
}
$txtUsuario = ''
if ($usuario -and $usuario -ne $usuarioAntes) { $txtUsuario = ' + usuario ' + $usuario }
$ok = Read-Host ('  Confirmar: nome ' + $nome + $txtUsuario + ' + MachineGuid novo + serie do C: nova? (S/N)')
if ($ok -notmatch '^[sS]') { Write-Host '  Cancelado. Nada foi alterado.'; return }

Log '===== NOVA IDENTIDADE: inicio ====='
$guidNovo = [guid]::NewGuid().ToString()
try {
  Set-ItemProperty -Path $cripto -Name MachineGuid -Value $guidNovo -ErrorAction Stop
  Log ("[OK] MachineGuid: $guidAntes -> $guidNovo")
} catch { Log ("[ERRO] MachineGuid: " + $_.Exception.Message) }

$wu = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'
foreach ($v in 'SusClientId','SusClientIdValidation','PingID','AccountDomainSid') {
  Remove-ItemProperty -Path $wu -Name $v -ErrorAction SilentlyContinue
}
Log '[OK] ID do Windows Update zerado (o Windows cria outro sozinho)'

# numero de serie do volume C: (VolumeID da Microsoft; vale depois de reiniciar)
$serieAntes = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").VolumeSerialNumber
$vid = $null
foreach ($c in @((Join-Path (Split-Path -Parent $env:NI_BAT) 'Volumeid64.exe'), '\\vmware-host\Shared Folders\otimizacoes\Volumeid64.exe')) {
  if (Test-Path -LiteralPath $c) { $vid = $c; break }
}
if (-not $vid) {
  # nao achou: baixa o oficial da Microsoft (Sysinternals)
  Log '[INFO] Volumeid64.exe nao encontrado: baixando do site da Microsoft (download.sysinternals.com)...'
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $zip = Join-Path $env:TEMP 'VolumeId.zip'
    $dirZip = Join-Path $env:TEMP 'VolumeId_mp'
    Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/VolumeId.zip' -OutFile $zip -UseBasicParsing -ErrorAction Stop
    if (Test-Path -LiteralPath $dirZip) { Remove-Item -LiteralPath $dirZip -Recurse -Force -ErrorAction SilentlyContinue }
    Expand-Archive -LiteralPath $zip -DestinationPath $dirZip -Force -ErrorAction Stop
    $baixado = Join-Path $dirZip 'Volumeid64.exe'
    if (-not (Test-Path -LiteralPath $baixado)) { throw 'Volumeid64.exe nao veio dentro do zip' }
    Log '[OK] Volumeid64.exe baixado'
    $vid = $baixado
    try { Copy-Item -LiteralPath $baixado -Destination (Join-Path (Split-Path -Parent $env:NI_BAT) 'Volumeid64.exe') -Force -ErrorAction Stop; Log '[OK] copia do Volumeid64.exe guardada ao lado do BAT' } catch {}
    Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
  } catch { Log ('[ERRO] download do Volumeid64.exe: ' + $_.Exception.Message + ' (sem internet? baixe em https://learn.microsoft.com/sysinternals/downloads/volumeid)') }
}
if ($vid) {
  $tmp = Join-Path $env:TEMP 'Volumeid64.exe'
  Copy-Item -LiteralPath $vid -Destination $tmp -Force
  $serieNova = (-join ((48..57) + (65..70) | Get-Random -Count 4 | ForEach-Object { [char]$_ })) + '-' + (-join ((48..57) + (65..70) | Get-Random -Count 4 | ForEach-Object { [char]$_ }))
  $saida = & $tmp -accepteula C: $serieNova 2>&1 | Out-String
  if ($saida -match 'updated') { Log ("[OK] Serie do volume C: $serieAntes -> $serieNova (vale depois de reiniciar)") }
  else { Log ("[ERRO] Serie do volume C: " + $saida.Trim()) }
  Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
} else { Log '[AVISO] Volumeid64.exe nao encontrado nem baixado: serie do C: nao foi trocada (baixe em https://learn.microsoft.com/sysinternals/downloads/volumeid e coloque junto com este BAT)' }

# nome da conta de usuario (a pasta C:\Users\<antigo> continua com o nome antigo: trocar a pasta pode quebrar a conta)
if ($usuario -and $usuario -ne $usuarioAntes) {
  try {
    Rename-LocalUser -Name $usuarioAntes -NewName $usuario -ErrorAction Stop
    try { Set-LocalUser -Name $usuario -FullName $usuario -ErrorAction Stop } catch {}
    Log ("[OK] Conta de usuario: $usuarioAntes -> $usuario (a pasta do perfil continua C:\Users\$usuarioAntes)")
  } catch { Log ("[ERRO] Conta de usuario: " + $_.Exception.Message) }
} else { Log '[OK] Conta de usuario mantida' }

if ($nome -ne $nomeAntes) {
  try {
    Rename-Computer -NewName $nome -Force -ErrorAction Stop -WarningAction SilentlyContinue
    Log ("[OK] Nome do computador: $nomeAntes -> $nome (vale depois de reiniciar)")
  } catch { Log ("[ERRO] Nome do computador: " + $_.Exception.Message) }
} else { Log '[OK] Nome do computador mantido' }

Log '===== NOVA IDENTIDADE: fim ====='
Write-Host ''
$r = Read-Host '  Reiniciar a VM agora para aplicar? (S/N)'
if ($r -match '^[sS]') { Restart-Computer -Force }
else { Write-Host '  Lembre de reiniciar a VM antes de abrir o jogo.' }
