@echo off
REM ==========================================================================
REM  Mini Meira - otimizar a VM (rodar DENTRO da maquina virtual, uma vez).
REM  Grava a politica do Windows "sessoes de Area de Trabalho Remota desenhadas
REM  pela placa de video" (bEnumerateHWBeforeSW = 1). Nao mexe no VMware.
REM  Vale a partir do proximo login da sessao: Deslogar e Iniciar no Mini Meira
REM  (com o bot PARADO).
REM ==========================================================================

REM pede administrador se ainda nao for
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v bEnumerateHWBeforeSW /t REG_DWORD /d 1 /f >nul
if errorlevel 1 (
  echo.
  echo FALHOU: nao consegui gravar a politica. Rode este arquivo como administrador.
  echo.
  pause
  exit /b 1
)

reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v bEnumerateHWBeforeSW
echo.
echo PRONTO: a VM vai desenhar a sessao do Mini Meira pela placa de video.
echo Agora, no Mini Meira, faca Deslogar e Iniciar desta VM (com o bot PARADO).
echo.
echo Para desfazer: reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v bEnumerateHWBeforeSW /f
echo.
pause
