@echo off
title Central de Manutencao - GEWORK
set "URL=https://raw.githubusercontent.com/geworkm/Central-Manutencao/main/Central-Manutencao.ps1"
set "PS1=%TEMP%\Central-Manutencao.ps1"

echo Baixando a Central de Manutencao...
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; Invoke-WebRequest -UseBasicParsing -Uri '%URL%' -OutFile '%PS1%'"
if errorlevel 1 (
    echo Falha ao baixar o script. Verifique a internet.
    pause
    exit /b 1
)

echo Abrindo PowerShell (aceite o pedido de Administrador)...
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
