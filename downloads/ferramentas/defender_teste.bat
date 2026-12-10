@echo off
setlocal EnableExtensions
title Defender - teste de desempenho (MProject)
REM ============================================================
REM  Desliga a protecao em tempo real do Defender por X horas (ate 1 semana),
REM  para testes de desempenho. Religa sozinho no fim (tarefa
REM  agendada do Windows), mesmo se esta janela for fechada.
REM ============================================================

REM --- pede administrador (tela do Windows) ---
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

:menu
cls
echo ==========================================================
echo   Defender - teste de desempenho (MProject)
echo ==========================================================
echo   Lendo o status do Defender (pode levar alguns segundos)...
powershell -NoProfile -Command "$s=Get-MpComputerStatus; $t=Get-ScheduledTask -TaskName 'MProject - religar Defender' -ErrorAction SilentlyContinue; '  Protecao em tempo real ....: ' + $(if($s.RealTimeProtectionEnabled){'LIGADA'}else{'DESLIGADA'}); '  Protecao contra adulteracao: ' + $(if($s.IsTamperProtected){'LIGADA'}else{'desligada'}); if($t){'  Religa sozinho em .........: ' + ([datetime]$t.Triggers[0].StartBoundary).ToString('dd/MM HH:mm')}"
echo.
echo   1 - Desligar por um tempo, ate 1 semana (religa sozinho)
echo   2 - Religar agora
echo   3 - Sair
echo.
choice /c 123 /n /m "  Escolha 1, 2 ou 3: "
if errorlevel 3 exit /b
if errorlevel 2 goto religar

:desligar
set "HRS="
set /p "HRS=  Por quantas horas? (1 a 168, Enter = 168 = 1 semana): "
if "%HRS%"=="" set "HRS=168"
for /f "delims=0123456789" %%a in ("%HRS%") do goto desligar
if %HRS% LSS 1 goto desligar
if %HRS% GTR 168 goto desligar

powershell -NoProfile -Command "if((Get-MpComputerStatus).IsTamperProtected){exit 2}; Set-MpPreference -DisableRealtimeMonitoring $true; Start-Sleep -Seconds 2; if((Get-MpComputerStatus).RealTimeProtectionEnabled){exit 3}; $a=New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -WindowStyle Hidden -Command Set-MpPreference -DisableRealtimeMonitoring $false; Unregister-ScheduledTask -TaskName ''MProject - religar Defender'' -Confirm:$false'; $t=New-ScheduledTaskTrigger -Once -At (Get-Date).AddHours(%HRS%); $c=New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries; Register-ScheduledTask -TaskName 'MProject - religar Defender' -Action $a -Trigger $t -Settings $c -User 'SYSTEM' -RunLevel Highest -Force | Out-Null; exit 0"
set "RES=%errorlevel%"
echo.
if "%RES%"=="0" (
  echo   OK: protecao em tempo real DESLIGADA por %HRS% horas.
  echo   Ela religa sozinha no fim, mesmo se voce fechar esta janela
  echo   ou se o PC estiver desligado na hora (religa assim que ligar).
  echo   Enquanto isso, evite baixar ou abrir arquivos de fora.
)
if "%RES%"=="2" (
  echo   Nao deu: a "Protecao contra adulteracao" esta LIGADA e bloqueia scripts.
  echo   Desligue na mao: Seguranca do Windows ^> Protecao contra virus e ameacas
  echo   ^> Gerenciar configuracoes ^> Protecao contra adulteracao. Depois rode de novo.
  echo   No fim do teste, ligue a Protecao contra adulteracao de volta.
)
if "%RES%"=="3" (
  echo   Nao deu: o Windows nao aceitou desligar. Pode ser politica da empresa
  echo   ou outro antivirus. Nada foi alterado.
)
echo.
pause
goto menu

:religar
powershell -NoProfile -Command "Set-MpPreference -DisableRealtimeMonitoring $false; Unregister-ScheduledTask -TaskName 'MProject - religar Defender' -Confirm:$false -ErrorAction SilentlyContinue"
echo.
echo   Protecao em tempo real religada.
echo.
pause
goto menu
