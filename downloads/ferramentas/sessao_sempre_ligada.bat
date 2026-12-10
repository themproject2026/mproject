@echo off
setlocal
title VM sempre ligada (MProject)
REM ============================================================
REM  Rodar DENTRO de cada VM. Deixa o Windows sem dormir, sem
REM  desligar a tela e sem bloquear (tela de bloqueio interrompe a
REM  captura de tela do bot). Grava log em C:\Users\Public.
REM  Para desfazer: Configuracoes > Sistema > Energia e suspensao.
REM ============================================================
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "LOG=C:\Users\Public\vm_sempre_ligada_log.txt"
echo ===== %date% %time% ===== >> "%LOG%"

echo Plano de energia: Alto desempenho
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >> "%LOG%" 2>&1

echo Tela nunca desliga / nunca suspende / nunca hiberna
powercfg /change monitor-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /change standby-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /change hibernate-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /change disk-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /hibernate off >> "%LOG%" 2>&1

echo Sem pedir senha ao voltar e sem protetor de tela
powercfg /setacvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 0 >> "%LOG%" 2>&1
powercfg /setactive SCHEME_CURRENT >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop" /v ScreenSaveActive /t REG_SZ /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop" /v ScreenSaverIsSecure /t REG_SZ /d 0 /f >> "%LOG%" 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoLockScreen /t REG_DWORD /d 1 /f >> "%LOG%" 2>&1

echo.
echo Pronto. Log em %LOG%
echo A VM nao vai mais dormir, desligar a tela nem bloquear sozinha.
echo.
pause
