@echo off
setlocal
title Apagar outros usuarios do Windows (MProject)
REM ============================================================
REM  Apaga TODAS as contas de usuario do Windows, menos a que esta ATIVA
REM  (a que rodou este BAT), junto com TODOS os arquivos delas
REM  (pastas C:\Users\<nome> e perfis no registro), para liberar espaco.
REM  Tambem apaga pastas de perfil que sobraram de contas ja apagadas.
REM  Serve no PC e na VM. A conta ativa precisa ser administradora.
REM  Nao mexe nas contas internas do Windows (Administrador, Convidado...).
REM  Grava log em C:\Users\Public\apagar_usuario_log.txt
REM ============================================================

net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

set "AU_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:AU_BAT); $i=$t.LastIndexOf('#==PS==#'); iex $t.Substring($i)"
echo.
pause
exit /b

#==PS==#
$ErrorActionPreference = 'Continue'
$log = 'C:\Users\Public\apagar_usuario_log.txt'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }
function Tamanho([string]$p){
  if (-not $p -or -not (Test-Path -LiteralPath $p)) { return 0 }
  $s = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
  if ($s) { return [math]::Round($s / 1GB, 2) } else { return 0 }
}

$sidAtivo = ([Security.Principal.WindowsIdentity]::GetCurrent()).User.Value
$nomeAtivo = $env:USERNAME
$todas = @(Get-LocalUser)
# contas internas do Windows (RID 500 Administrador, 501 Convidado, 503 DefaultAccount, 504 WDAGUtilityAccount)
$internas = @($todas | Where-Object { $_.SID.Value -match '-(500|501|503|504)$' })
$apagar = @($todas | Where-Object { $_.SID.Value -ne $sidAtivo -and ($internas.SID.Value -notcontains $_.SID.Value) })
$sidsFicam = @($sidAtivo) + @($internas | ForEach-Object { $_.SID.Value })

$perfis = @(Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special -and $_.LocalPath -like 'C:\Users\*' })
# perfis que sobraram sem conta (de contas ja apagadas)
$sidsContas = @($todas | ForEach-Object { $_.SID.Value })
$orfaos = @($perfis | Where-Object { ($sidsContas -notcontains $_.SID) -and ($sidsFicam -notcontains $_.SID) })

Write-Host ''
Write-Host '=========================================================='
Write-Host '  Apagar outros usuarios do Windows'
Write-Host '=========================================================='
Write-Host ('  Conta ATIVA (fica): ' + $nomeAtivo)
Write-Host ''
if ($apagar.Count -eq 0 -and $orfaos.Count -eq 0) { Write-Host '  Nao ha outras contas nem pastas de perfil para apagar.'; return }

Write-Host '  Calculando o tamanho das pastas...'
$lista = @()
foreach ($c in $apagar) {
  $pf = $perfis | Where-Object { $_.SID -eq $c.SID.Value } | Select-Object -First 1
  $lista += [pscustomobject]@{ Nome = $c.Name; Conta = $c; Perfil = $pf; Pasta = $(if ($pf) { $pf.LocalPath } else { '' }); GB = $(if ($pf) { Tamanho $pf.LocalPath } else { 0 }) }
}
foreach ($pf in $orfaos) {
  $lista += [pscustomobject]@{ Nome = '(sobra sem conta)'; Conta = $null; Perfil = $pf; Pasta = $pf.LocalPath; GB = (Tamanho $pf.LocalPath) }
}
$total = [math]::Round((($lista | Measure-Object -Property GB -Sum).Sum), 2)

Write-Host ''
Write-Host '  Vai ser APAGADO (conta e todos os arquivos):'
foreach ($x in $lista) {
  $txtPasta = if ($x.Pasta) { $x.Pasta + ' (' + $x.GB + ' GB)' } else { '(sem pasta)' }
  Write-Host ('   - ' + $x.Nome + '   ' + $txtPasta)
}
Write-Host ('  Total: ' + $total + ' GB. Nao tem volta.')
Write-Host ''
$ok = Read-Host '  Para confirmar, digite APAGAR'
if ($ok -cne 'APAGAR') { Write-Host '  Cancelado. Nada foi alterado.'; return }

Log ('===== APAGAR OUTROS USUARIOS (inicio; ativa: ' + $nomeAtivo + ') =====')
$abertas = 0
foreach ($x in $lista) {
  if ($x.Perfil -and $x.Perfil.Loaded) {
    Log ('[AVISO] ' + $x.Nome + ': perfil aberto (logado ou com algo rodando); pulado. Reinicie e rode de novo.')
    $abertas++
    continue
  }
  if ($x.Perfil) {
    $caminho = $x.Perfil.LocalPath
    try {
      Remove-CimInstance -InputObject $x.Perfil -ErrorAction Stop
      Log ('[OK] ' + $x.Nome + ': perfil e pasta apagados ' + $caminho + ' (' + $x.GB + ' GB)')
    } catch { Log ('[ERRO] ' + $x.Nome + ': perfil: ' + $_.Exception.Message) }
    if (Test-Path -LiteralPath $caminho) {
      Remove-Item -LiteralPath $caminho -Recurse -Force -ErrorAction SilentlyContinue
      if (Test-Path -LiteralPath $caminho) { Log ('[AVISO] ' + $x.Nome + ': sobrou parte de ' + $caminho + ' (reinicie e rode de novo)') }
    }
  }
  if ($x.Conta) {
    try {
      Remove-LocalUser -SID $x.Conta.SID -ErrorAction Stop
      Log ('[OK] Conta apagada: ' + $x.Nome)
    } catch { Log ('[ERRO] Conta ' + $x.Nome + ': ' + $_.Exception.Message) }
  }
}
Log ('===== APAGAR OUTROS USUARIOS (fim) =====')
Write-Host ''
if ($abertas -gt 0) { Write-Host '  Algumas contas estavam abertas e foram puladas: reinicie, entre direto na conta ativa e rode de novo.' }
Write-Host '  Se for uma VM: o espaco ficou livre dentro dela, mas o disco virtual nao encolhe sozinho.'
Write-Host '  Para devolver o espaco ao PC: desligue a VM e use VM > Settings > Hard Disk > Compact.'
