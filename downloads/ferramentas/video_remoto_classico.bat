@echo off
setlocal
title Video remoto classico (MProject)
REM ============================================================
REM  Rodar DENTRO de cada VM (Sessao Ja Existente).
REM  Faz a Area de Trabalho Remota parar de usar o driver de video
REM  novo (RdpIdd.dll / WDDM), que pode travar quando a VM engasga
REM  e derruba a sessao (codigo 17). Volta ao driver antigo.
REM  Precisa reiniciar a VM. Para desfazer: BAT 08 - Reversao.
REM  Grava log em C:\Users\Public.
REM ============================================================
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "LOG=C:\Users\Public\video_remoto_log.txt"
echo ===== %date% %time% VIDEO REMOTO CLASSICO ===== >> "%LOG%"

echo Desligando o driver de video WDDM da Area de Trabalho Remota...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v fEnableWddmDriver /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
if errorlevel 1 (
  echo [ERRO] Nao foi possivel gravar a configuracao. Veja o log: %LOG%
  echo [ERRO] falhou ao gravar fEnableWddmDriver >> "%LOG%"
  pause
  exit /b 1
)
echo [OK] fEnableWddmDriver = 0 >> "%LOG%"
gpupdate /target:computer /force >> "%LOG%" 2>&1

echo.
echo Pronto. Log em %LOG%
echo A mudanca so vale depois de REINICIAR a VM.
echo.
choice /c SN /m "Reiniciar a VM agora"
if errorlevel 2 (
  echo Ok, reinicie quando puder.
  pause
  exit /b
)
echo reiniciando >> "%LOG%"
shutdown /r /t 5 /c "MProject: reiniciando para aplicar o video remoto classico"
