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
# Desfazer otimizacao - volta cada ajuste ao valor que estava antes, usando o backup do Otimizar PC
$ErrorActionPreference = 'Continue'
$pasta  = Split-Path -Parent $env:MM_BAT
$log    = Join-Path $pasta 'otimizar_pc_log.txt'
$backup = Join-Path $pasta 'otimizar_pc_backup.json'
function Log([string]$t){ Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $t); Write-Host $t }

Log '===== DESFAZER OTIMIZACAO: inicio ====='
if (-not (Test-Path -LiteralPath $backup)) { Log "[ERRO] nao achei $backup (ele fica na mesma pasta do Otimizar PC.bat)."; return }
$bk = @(Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json)
$precisaDefault = @($bk | Where-Object { $_.Caminho -like '*MM_DEFAULT*' }).Count -gt 0
if ($precisaDefault) { & reg.exe load 'HKU\MM_DEFAULT' "$env:SystemDrive\Users\Default\NTUSER.DAT" 2>$null | Out-Null }
foreach ($e in $bk) {
  try {
    if ($null -eq $e.Antes) {
      Remove-ItemProperty -Path $e.Caminho -Name $e.Nome -ErrorAction SilentlyContinue
      Log "  [OK] removido: $($e.Caminho) -> $($e.Nome)"
    } else {
      if (-not (Test-Path -Path $e.Caminho)) { New-Item -Path $e.Caminho -Force | Out-Null }
      $tipo = if ($e.Tipo) { $e.Tipo } else { 'String' }
      New-ItemProperty -Path $e.Caminho -Name $e.Nome -Value $e.Antes -PropertyType $tipo -Force | Out-Null
      Log "  [OK] restaurado: $($e.Caminho) -> $($e.Nome)"
    }
  } catch { Log "  [ERRO] $($e.Caminho) -> $($e.Nome) : $($_.Exception.Message)" }
}
if ($precisaDefault) { [gc]::Collect(); Start-Sleep -Milliseconds 500; & reg.exe unload 'HKU\MM_DEFAULT' 2>$null | Out-Null }
Rename-Item -LiteralPath $backup -NewName ('otimizar_pc_backup_usado_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.json') -ErrorAction SilentlyContinue
Log 'Vincular ao Celular foi desinstalado: se quiser de volta, instale pela Microsoft Store.'
Log 'Reinicie o PC para tudo voltar ao normal.'
Log '===== DESFAZER OTIMIZACAO: fim ====='
