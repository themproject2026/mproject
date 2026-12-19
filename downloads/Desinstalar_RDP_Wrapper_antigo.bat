@echo off
setlocal
title Desinstalar RDP Wrapper antigo
REM (19/12) Remove um RDP Wrapper de terceiros (ex.: TermWrap.dll) que impede o motor do Mini Meira de instalar
REM ("Another third-party TermService library is installed"). Volta o servico de Area de Trabalho Remota para o
REM termsrv.dll original do Windows e apaga a pasta C:\Program Files\RDP Wrapper. Depois e so reiniciar o PC e
REM abrir o Mini Meira, que instala o motor dele.

REM --- precisa de administrador ---
net session >nul 2>&1
if errorlevel 1 (
    echo Pedindo permissao de administrador...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

set "CHAVE=HKLM\SYSTEM\CurrentControlSet\Services\TermService\Parameters"
set "PASTA=%ProgramFiles%\RDP Wrapper"

echo.
echo ============================================================
echo  Desinstalar RDP Wrapper antigo
echo ============================================================
echo.
echo ATENCAO: se voce esta conectado neste PC por Area de Trabalho Remota,
echo a conexao vai cair durante o processo. Rode direto no PC.
echo.
echo Biblioteca do servico agora:
reg query "%CHAVE%" /v ServiceDll
echo.

reg query "%CHAVE%" /v ServiceDll | findstr /i /c:"System32\termsrv.dll" >nul
if not errorlevel 1 (
    echo O servico ja usa o termsrv.dll original do Windows. Nada para desfazer no servico.
    goto PASTA
)

pause

echo.
echo Parando o servico de Area de Trabalho Remota...
net stop TermService /y

echo Voltando o servico para o termsrv.dll original do Windows...
reg add "%CHAVE%" /v ServiceDll /t REG_EXPAND_SZ /d "%%SystemRoot%%\System32\termsrv.dll" /f
if errorlevel 1 (
    echo.
    echo [ERRO] Nao consegui alterar o registro. Nada foi apagado.
    goto FIM
)

echo Ligando o servico de novo...
net start TermService

:PASTA
echo.
REM tarefas agendadas de atualizacao automatica de outros RDP Wrappers
for /f "tokens=1 delims=," %%T in ('schtasks /query /fo csv /nh 2^>nul ^| findstr /i /c:"RDPWrap" /c:"RDP Wrapper"') do (
    echo Removendo tarefa agendada %%~T
    schtasks /delete /tn %%T /f >nul 2>&1
)

if exist "%PASTA%" (
    echo Apagando a pasta "%PASTA%"...
    rmdir /s /q "%PASTA%" 2>nul
)
if exist "%PASTA%" (
    echo.
    echo A pasta ainda esta em uso. REINICIE O PC e rode este arquivo de novo
    echo para terminar de apagar.
    goto FIM
)

echo.
echo Biblioteca do servico agora:
reg query "%CHAVE%" /v ServiceDll
echo.
echo PRONTO. Reinicie o PC e abra o Mini Meira: ele instala o motor dele.

:FIM
echo.
pause
endlocal
