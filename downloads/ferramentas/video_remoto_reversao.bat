@echo off
setlocal
title Video remoto - reversao (MProject)
REM ============================================================
REM  Desfaz o BAT 08: a Area de Trabalho Remota volta a usar o
REM  driver de video padrao do Windows. Precisa reiniciar a VM.
REM ============================================================
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "LOG=C:\Users\Public\video_remoto_log.txt"
echo ===== %date% %time% REVERSAO ===== >> "%LOG%"
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v fEnableWddmDriver /f >> "%LOG%" 2>&1
echo [OK] fEnableWddmDriver removido (padrao do Windows) >> "%LOG%"
gpupdate /target:computer /force >> "%LOG%" 2>&1
echo.
echo Pronto. Log em %LOG%
echo A mudanca so vale depois de REINICIAR a VM.
echo.
choice /c SN /m "Reiniciar a VM agora"
if errorlevel 2 (
  pause
  exit /b
)
shutdown /r /t 5 /c "MProject: reiniciando para desfazer o video remoto classico"
