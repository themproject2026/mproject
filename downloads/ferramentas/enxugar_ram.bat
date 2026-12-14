@echo off
setlocal EnableDelayedExpansion
title Enxugador de RAM - MProject
color 0B

:: ================================================================
::  ENXUGADOR DE RAM - MProject
::  NAO desativa o Windows Defender. Tudo reversivel (opcao 4).
:: ================================================================

:: ---- Auto-elevacao para Administrador ----
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Solicitando permissao de administrador...
    powershell -Command "Start-Process '%~f0' -Verb RunAs" >nul 2>&1
    exit /b
)

cd /d "%~dp0"
set "BKP=%~dp0backup_enxugador.txt"

:MENU
cls
echo ===============================================
echo         ENXUGADOR DE RAM - MProject
echo      (NAO mexe no Windows Defender)
echo ===============================================
echo.
for /f "skip=1 tokens=1" %%a in ('wmic OS get FreePhysicalMemory 2^>nul') do (
    if not "%%a"=="" (set /a FREE=%%a/1024 & goto :gotmem)
)
:gotmem
if defined FREE echo   Memoria livre agora: !FREE! MB
echo.
echo   [1] AGRESSIVO - VM ou PC de bot (recem formatado)
echo   [2] CONSERVADOR - PC de uso diario
echo   [3] Somente limpar temporarios
echo   [4] REVERTER (religa tudo que foi desligado)
echo   [0] Sair
echo.
set /p "OP=Escolha e tecle ENTER: "

if "%OP%"=="1" goto AGRESSIVO
if "%OP%"=="2" goto CONSERVADOR
if "%OP%"=="3" goto TEMP_ONLY
if "%OP%"=="4" goto REVERTER
if "%OP%"=="0" exit /b
goto MENU

:: ---------------------------------------------------------------
:BACKUP
echo. >> "%BKP%"
echo === Backup em %date% %time% === >> "%BKP%"
for %%S in (SysMain WSearch DiagTrack dmwappushservice Spooler MapsBroker WbioSrvc XblAuthManager XblGameSave XboxNetApiSvc XboxGipSvc WMPNetworkSvc RetailDemo Fax) do (
    for /f "tokens=3" %%V in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\%%S" /v Start 2^>nul ^| find "Start"') do (
        echo %%S=%%V >> "%BKP%"
    )
)
goto :eof

:KILL
sc stop "%~1" >nul 2>&1
sc config "%~1" start= disabled >nul 2>&1
echo   - %~1 desligado
goto :eof

:VISUAL_PERF
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" /v VisualFXSetting /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\DWM" /v EnableAeroPeek /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v EnableTransparency /t REG_DWORD /d 0 /f >nul 2>&1
echo   - Efeitos visuais em modo desempenho
goto :eof

:BGAPPS_OFF
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" /v GlobalUserDisabled /t REG_DWORD /d 1 /f >nul 2>&1
echo   - Apps em segundo plano desligados
goto :eof

:TASKS_OFF
for %%T in (
  "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser"
  "\Microsoft\Windows\Application Experience\ProgramDataUpdater"
  "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator"
  "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
  "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector"
) do schtasks /Change /TN %%T /Disable >nul 2>&1
echo   - Tarefas de telemetria desativadas
goto :eof

:CLEAN_TEMP
del /q /f /s "%TEMP%\*" >nul 2>&1
del /q /f /s "%SystemRoot%\Temp\*" >nul 2>&1
del /q /f /s "%SystemRoot%\Prefetch\*" >nul 2>&1
echo   - Temporarios limpos
goto :eof

:: ---------------------------------------------------------------
:AGRESSIVO
cls
echo === AGRESSIVO (VM ou PC de bot) ===
echo.
call :BACKUP
for %%S in (SysMain WSearch DiagTrack dmwappushservice Spooler MapsBroker WbioSrvc XblAuthManager XblGameSave XboxNetApiSvc XboxGipSvc WMPNetworkSvc RetailDemo Fax) do call :KILL %%S
call :TASKS_OFF
call :VISUAL_PERF
call :BGAPPS_OFF
powercfg -h off >nul 2>&1 & echo   - Hibernacao desligada (libera disco)
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >nul 2>&1 & echo   - Plano de energia: Alto desempenho
call :CLEAN_TEMP
echo.
echo CONCLUIDO. Recomendado reiniciar.
echo  (Spooler desligado = sem impressao; Busca desligada = sem indexacao)
echo.
pause
goto MENU

:CONSERVADOR
cls
echo === CONSERVADOR (PC de uso diario) ===
echo  (mantem Busca, SysMain, Spooler e Hibernacao)
echo.
call :BACKUP
for %%S in (DiagTrack dmwappushservice MapsBroker XblAuthManager XblGameSave XboxNetApiSvc XboxGipSvc WMPNetworkSvc RetailDemo Fax) do call :KILL %%S
call :TASKS_OFF
call :VISUAL_PERF
call :BGAPPS_OFF
call :CLEAN_TEMP
echo.
echo CONCLUIDO. Recomendado reiniciar.
echo.
pause
goto MENU

:TEMP_ONLY
cls
echo === LIMPAR TEMPORARIOS ===
echo.
call :CLEAN_TEMP
echo.
pause
goto MENU

:: ---------------------------------------------------------------
:REVERTER
cls
echo === REVERTER (religando servicos e tarefas) ===
echo.
sc config SysMain start= auto >nul 2>&1 & sc start SysMain >nul 2>&1
sc config WSearch start= delayed-auto >nul 2>&1 & sc start WSearch >nul 2>&1
sc config DiagTrack start= auto >nul 2>&1 & sc start DiagTrack >nul 2>&1
sc config Spooler start= auto >nul 2>&1 & sc start Spooler >nul 2>&1
for %%S in (dmwappushservice MapsBroker WbioSrvc XblAuthManager XblGameSave XboxNetApiSvc XboxGipSvc WMPNetworkSvc RetailDemo Fax) do (
    sc config %%S start= demand >nul 2>&1
)
echo   - Servicos restaurados para o padrao
for %%T in (
  "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser"
  "\Microsoft\Windows\Application Experience\ProgramDataUpdater"
  "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator"
  "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
  "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector"
) do schtasks /Change /TN %%T /Enable >nul 2>&1
echo   - Tarefas reativadas
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" /v VisualFXSetting /t REG_DWORD /d 0 /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" /v GlobalUserDisabled /f >nul 2>&1
powercfg -h on >nul 2>&1
echo   - Efeitos visuais, apps em 2o plano e hibernacao restaurados
echo.
echo REVERSAO CONCLUIDA. Recomendado reiniciar.
echo.
pause
goto MENU
