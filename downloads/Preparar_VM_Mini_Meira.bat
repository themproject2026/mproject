@echo off
setlocal
title Preparar VM para o Mini Meira (MProject)
REM ============================================================
REM  Rodar DENTRO de cada VM (uma vez). Deixa a VM pronta para o
REM  Mini Meira abrir o Windows dela pela Area de Trabalho Remota:
REM   1) liga a Area de Trabalho Remota
REM   2) libera a porta 3389 no firewall do Windows
REM   3) marca a rede da VM como Privada
REM   4) sessao da Area de Trabalho Remota desenhada pela placa de
REM      video da VM (politica bEnumerateHWBeforeSW = 1; vale no
REM      proximo login da sessao: Deslogar e Iniciar no Mini Meira)
REM   5) desliga a telemetria de compatibilidade do Windows
REM      (CompatTelRunner: roda sozinha e come ~1 nucleo da VM)
REM   6) desempenho: plano de energia Alto desempenho, tela/suspensao
REM      nunca desligam (o bot le a tela do console) e efeitos
REM      visuais do Windows desligados (vale no proximo login)
REM   7) confere se a porta esta escutando e mostra o IP
REM  O firewall/VPN do Kaspersky NAO da para mudar por aqui (ele
REM  protege as proprias configuracoes): o passo a passo aparece no
REM  fim, se o Kaspersky estiver instalado.
REM  Log em C:\Users\Public\preparar_vm_minimeira_log.txt
REM ============================================================
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "LOG=C:\Users\Public\preparar_vm_minimeira_log.txt"
echo ===== %date% %time% ===== >> "%LOG%"

echo [1/7] Ligando a Area de Trabalho Remota...
reg add "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server" /v fDenyTSConnections /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
sc config TermService start= demand >> "%LOG%" 2>&1
net start TermService >> "%LOG%" 2>&1

echo [2/7] Liberando a porta 3389 no firewall do Windows...
REM grupo "Area de Trabalho Remota" pelo codigo do Windows (vale em qualquer idioma)
netsh advfirewall firewall set rule group="@FirewallAPI.dll,-28752" new enable=Yes >> "%LOG%" 2>&1
netsh advfirewall firewall delete rule name="RDP Mini Meira" >> "%LOG%" 2>&1
netsh advfirewall firewall add rule name="RDP Mini Meira" dir=in action=allow protocol=TCP localport=3389 profile=any >> "%LOG%" 2>&1

echo [3/7] Marcando a rede da VM como Privada...
powershell -NoProfile -Command "Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private" >> "%LOG%" 2>&1

echo [4/7] Sessao pela placa de video da VM...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services" /v bEnumerateHWBeforeSW /t REG_DWORD /d 1 /f >> "%LOG%" 2>&1
if errorlevel 1 (
  echo   [ATENCAO] Nao consegui gravar a politica da placa de video.
) else (
  echo   [OK] Politica gravada; vale no proximo login da sessao ^(Deslogar e Iniciar no Mini Meira, com o bot PARADO^).
)

echo [5/7] Desligando a telemetria de compatibilidade do Windows...
taskkill /f /im CompatTelRunner.exe >> "%LOG%" 2>&1
for %%t in ("\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser" "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp" "\Microsoft\Windows\Application Experience\ProgramDataUpdater" "\Microsoft\Windows\Application Experience\StartupAppTask" "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator" "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip") do (
  schtasks /Change /TN %%t /Disable >> "%LOG%" 2>&1
)
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" /v AITEnable /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" /v DisableInventory /t REG_DWORD /d 1 /f >> "%LOG%" 2>&1
schtasks /Query /TN "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser" 2>nul | findstr /i /c:"Desabilitad" /c:"Disabled" >nul
if errorlevel 1 (
  schtasks /Query /TN "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser" >nul 2>&1
  if errorlevel 1 ( echo   [OK] Tarefa de telemetria nao existe nesta versao do Windows. ) else ( echo   [ATENCAO] Nao consegui desligar a tarefa de telemetria - veja o log. )
) else (
  echo   [OK] Telemetria de compatibilidade desligada.
)

echo [6/7] Desempenho: Alto desempenho, tela sempre ligada e sem efeitos visuais...
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >> "%LOG%" 2>&1
if errorlevel 1 (
  powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >> "%LOG%" 2>&1
  powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >> "%LOG%" 2>&1
)
if errorlevel 1 ( echo   [ATENCAO] Plano Alto desempenho nao disponivel - veja o log. ) else ( echo   [OK] Plano de energia: Alto desempenho. )
REM a tela do console nunca apaga nem suspende: apagada, o bot pode ficar sem imagem para ler
powercfg /change monitor-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /change standby-timeout-ac 0 >> "%LOG%" 2>&1
powercfg /change hibernate-timeout-ac 0 >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop" /v ScreenSaveActive /t REG_SZ /d 0 /f >> "%LOG%" 2>&1
echo   [OK] Tela, suspensao e protecao de tela: nunca.
REM efeitos visuais no "melhor desempenho", mantendo as letras suavizadas (o texto continua igual)
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" /v VisualFXSetting /t REG_DWORD /d 3 /f >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop" /v UserPreferencesMask /t REG_BINARY /d 9012038010000000 /f >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop" /v FontSmoothing /t REG_SZ /d 2 /f >> "%LOG%" 2>&1
reg add "HKCU\Control Panel\Desktop\WindowMetrics" /v MinAnimate /t REG_SZ /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v TaskbarAnimations /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v ListviewAlphaSelect /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v ListviewShadow /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Software\Microsoft\Windows\DWM" /v EnableAeroPeek /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v EnableTransparency /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
echo   [OK] Efeitos visuais desligados ^(vale no proximo login desta conta^).

echo [7/7] Conferindo...
timeout /t 3 /nobreak >nul
netstat -an | findstr /r /c:":3389 .*LISTENING" /c:":3389 .*ESCUTANDO" >nul
if errorlevel 1 (
  echo   [ATENCAO] A porta 3389 NAO esta escutando. Reinicie a VM e rode este BAT de novo.
  echo   porta 3389 nao escutando >> "%LOG%"
) else (
  echo   [OK] Area de Trabalho Remota escutando na porta 3389.
  echo   porta 3389 escutando >> "%LOG%"
)
echo.
echo IP desta VM (o Mini Meira acha sozinho; so para conferir):
powershell -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { '   ' + $_.InterfaceAlias + ': ' + $_.IPAddress }"
echo.
echo Lembrete: a conta do Windows desta VM PRECISA ter senha (sem senha a conexao e recusada).

powershell -NoProfile -Command "if (Get-Service -Name 'AVP*' -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
if not errorlevel 1 (
  echo   Kaspersky encontrado >> "%LOG%"
  echo.
  echo ============================================================
  echo  KASPERSKY INSTALADO NESTA VM - faca no Kaspersky, a mao:
  echo   1^) Configuracoes ^> Seguranca ^> Firewall ^> Redes:
  echo      a rede desta VM como "Confiavel" ^(senao ele bloqueia
  echo      a porta 3389 e o Mini Meira nao conecta^).
  echo   2^) VPN: ligue "Acesso a rede local" ^(ou exclusoes / split
  echo      tunneling^), para a VPN nao cortar a conexao do seu PC.
  echo ============================================================
)
echo.
echo Pronto. Log em %LOG%
echo.
pause
