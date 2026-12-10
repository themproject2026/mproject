@echo off
setlocal
title Preparar VM para o Mini Meira (MProject)
REM ============================================================
REM  Rodar DENTRO de cada VM (uma vez). Deixa a VM pronta para o
REM  Mini Meira abrir o Windows dela pela Area de Trabalho Remota:
REM   1) liga a Area de Trabalho Remota
REM   2) libera a porta 3389 no firewall do Windows
REM   3) marca a rede da VM como Privada
REM   4) confere se a porta esta escutando e mostra o IP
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

echo [1/4] Ligando a Area de Trabalho Remota...
reg add "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server" /v fDenyTSConnections /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
sc config TermService start= demand >> "%LOG%" 2>&1
net start TermService >> "%LOG%" 2>&1

echo [2/4] Liberando a porta 3389 no firewall do Windows...
REM grupo "Area de Trabalho Remota" pelo codigo do Windows (vale em qualquer idioma)
netsh advfirewall firewall set rule group="@FirewallAPI.dll,-28752" new enable=Yes >> "%LOG%" 2>&1
netsh advfirewall firewall delete rule name="RDP Mini Meira" >> "%LOG%" 2>&1
netsh advfirewall firewall add rule name="RDP Mini Meira" dir=in action=allow protocol=TCP localport=3389 profile=any >> "%LOG%" 2>&1

echo [3/4] Marcando a rede da VM como Privada...
powershell -NoProfile -Command "Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private" >> "%LOG%" 2>&1

echo [4/4] Conferindo...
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
