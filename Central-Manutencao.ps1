<#
.SYNOPSIS
    Script de Manutenção, Reparo, Softwares Base e Office
    Requer privilégios de Administrador.
#>

# Força execução como Administrador
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Elevando privilégios para Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    Exit
}

# Configurações de Console e TLS
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
$Host.UI.RawUI.WindowTitle = "Central de Manutenção, Reparo e Instalação - Admin"

function Desenhar-Cabecalho {
    Clear-Host
    Write-Host "  ========================================================================" -ForegroundColor Cyan
    Write-Host "   __  __          _   _ _   _ _____ _   _  _____    _    ____ ___ " -ForegroundColor Cyan
    Write-Host "  |  \/  |   /\   | \ | | | | |_   _| \ | |/ ____|  / \  |  _ \_ _|" -ForegroundColor Cyan
    Write-Host "  | |\/| |  /  \  |  \| | | | | | | |  \| | |  __  / _ \ | |_) | | " -ForegroundColor Cyan
    Write-Host "  | |  | | / /\ \ | . ` | |_| | | | | . ` | | |_ |/ ___ \|  __/| | " -ForegroundColor Cyan
    Write-Host "  |_|  |_|/_/  \_\|_|\_|\____/  |_| |_|\_|\_____/_/   \_\_|  |___|" -ForegroundColor Cyan
    Write-Host "  ========================================================================" -ForegroundColor Cyan
    Write-Host "   SISTEMA DE GESTÃO, REPARO E AUTOMAÇÃO INTEGRADA              " -ForegroundColor DarkCyan
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray
}

function Pausar-Retorno {
    Write-Host ""
    Write-Host "  [OK] Operação finalizada." -ForegroundColor Green
    Write-Host "  Pressione qualquer tecla para retornar ao menu principal..." -ForegroundColor Yellow
    [void][System.Console]::ReadKey($true)
}

function Menu-Reparo {
    Clear-Host
    Write-Host "  ========================================================================" -ForegroundColor Yellow
    Write-Host "                           ROTINA DE REPARO DO SISTEMA                    " -ForegroundColor Yellow
    Write-Host "  ========================================================================" -ForegroundColor Yellow
    Write-Host ""

    # 1. Agendamento do CHKDSK /F /R
    Write-Host "  [1/3] Configurando CHKDSK /F /R no disco C: ..." -ForegroundColor Cyan
    Write-Host "  -> Enviando confirmação automática de agendamento na reinicialização..." -ForegroundColor DarkGray

    "S" | chkdsk C: /f /r | Out-Null
    Write-Host "  -> Verificação de disco (CHKDSK) agendada com sucesso para o próximo boot." -ForegroundColor Green
    Write-Host ""

    # 2. SFC /SCANNOW
    Write-Host "  [2/3] Executando SFC /SCANNOW (Verificação e Correção de Arquivos)..." -ForegroundColor Cyan
    Write-Host "  -> O processo será exibido abaixo em tempo real:" -ForegroundColor DarkGray
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray
    sfc /scannow
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray
    Write-Host "  -> Etapa do SFC concluída." -ForegroundColor Green
    Write-Host ""

    # 3. DISM RestoreHealth
    Write-Host "  [3/3] Executando DISM /Online /Cleanup-Image /RestoreHealth..." -ForegroundColor Cyan
    Write-Host "  -> Aguarde a análise da imagem e recuperação de componentes..." -ForegroundColor DarkGray
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray
    dism.exe /Online /Cleanup-Image /RestoreHealth
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray
    Write-Host "  -> Etapa do DISM concluída." -ForegroundColor Green

    Pausar-Retorno
}

# =====================================================================
# PROGRESSO: barra GERAL (Id 0) + barra UNIFICADA do programa atual (Id 1)
# Cada programa vale 1 "fatia" da barra geral:
#   0%  - 50% da fatia = download (bytes reais)
#   50% - 100% da fatia = instalação (estimada pelo tempo; instaladores
#                         silenciosos não informam porcentagem)
# =====================================================================
function Mostrar-Progresso {
    param (
        [int]$Indice,
        [int]$Total,
        [string]$Nome,
        [string]$Fase,
        [double]$FracaoItem,
        [string]$Detalhe
    )
    if ($FracaoItem -lt 0) { $FracaoItem = 0 }
    if ($FracaoItem -gt 1) { $FracaoItem = 1 }
    $Geral = [Math]::Min(100, [int]((($Indice - 1) + $FracaoItem) / $Total * 100))
    $Item  = [int]($FracaoItem * 100)

    Write-Progress -Id 0 -Activity "INSTALAÇÃO GERAL - programa $Indice de $Total" `
                   -Status "$Geral% concluído | Atual: $Nome" -PercentComplete $Geral
    Write-Progress -Id 1 -ParentId 0 -Activity "$Nome ($Item%)" `
                   -Status "$Fase $Detalhe" -PercentComplete $Item
}

function Baixar-ComProgresso {
    param (
        [string]$Url,
        [string]$Destino,
        [string]$Nome,
        [int]$Indice,
        [int]$Total
    )
    $Req = [System.Net.HttpWebRequest]::Create($Url)
    $Req.UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
    $Req.AllowAutoRedirect = $true
    $Resp = $Req.GetResponse()
    $TotalBytes = $Resp.ContentLength
    $Entrada = $Resp.GetResponseStream()
    $Saida = [System.IO.File]::Create($Destino)
    $Buffer = New-Object byte[] 65536
    $Lidos = [long]0
    $Inicio = Get-Date
    $UltimaAtualizacao = [DateTime]::MinValue

    try {
        while (($N = $Entrada.Read($Buffer, 0, $Buffer.Length)) -gt 0) {
            $Saida.Write($Buffer, 0, $N)
            $Lidos += $N
            if (((Get-Date) - $UltimaAtualizacao).TotalMilliseconds -ge 200) {
                $UltimaAtualizacao = Get-Date
                $Decorrido = [Math]::Max(0.1, ((Get-Date) - $Inicio).TotalSeconds)
                $Velocidade = $Lidos / 1MB / $Decorrido
                $BaixadoMB = [Math]::Round($Lidos / 1MB, 1)
                if ($TotalBytes -gt 0) {
                    $Fracao = $Lidos / $TotalBytes
                    $TotalMB = [Math]::Round($TotalBytes / 1MB, 1)
                    $Restante = [TimeSpan]::FromSeconds([int](($TotalBytes - $Lidos) / 1MB / [Math]::Max(0.01, $Velocidade)))
                    $Detalhe = "{0} MB de {1} MB | {2:N1} MB/s | restante {3:mm\:ss}" -f $BaixadoMB, $TotalMB, $Velocidade, $Restante
                } else {
                    $Fracao = 0
                    $Detalhe = "{0} MB | {1:N1} MB/s" -f $BaixadoMB, $Velocidade
                }
                Mostrar-Progresso -Indice $Indice -Total $Total -Nome $Nome -Fase "Baixando:" -FracaoItem ($Fracao * 0.5) -Detalhe $Detalhe
            }
        }
    } finally {
        $Saida.Close(); $Entrada.Close(); $Resp.Close()
    }
}

function Aguardar-Processo {
    param (
        [System.Diagnostics.Process]$Processo,
        [string]$Nome,
        [string]$Fase,
        [double]$FracaoInicial,
        [int]$Indice,
        [int]$Total
    )
    $Inicio = Get-Date
    while (-not $Processo.HasExited) {
        $Segundos = ((Get-Date) - $Inicio).TotalSeconds
        # Avança rápido no começo e desacelera (nunca passa de 95% antes de terminar)
        $Fracao = $FracaoInicial + ((0.95 - $FracaoInicial) * (1 - [Math]::Exp(-$Segundos / 60)))
        $Detalhe = "(estimado) tempo: {0:mm\:ss}" -f [TimeSpan]::FromSeconds([int]$Segundos)
        Mostrar-Progresso -Indice $Indice -Total $Total -Nome $Nome -Fase $Fase -FracaoItem $Fracao -Detalhe $Detalhe
        Start-Sleep -Milliseconds 500
    }
    $Processo.WaitForExit()
}

function Baixar-E-Instalar {
    param (
        [string]$Nome,
        [string]$Url,
        [string]$NomeArquivo,
        [string]$Argumentos,
        [int]$Indice = 1,
        [int]$Total = 1
    )

    $PastaTemp = [System.IO.Path]::Combine($env:TEMP, "InstaladoresSetup")
    if (-not (Test-Path $PastaTemp)) { New-Item -Path $PastaTemp -ItemType Directory -Force | Out-Null }
    $Destino = Join-Path $PastaTemp $NomeArquivo

    Write-Host "  [$Indice/$Total] $Nome" -ForegroundColor White
    Write-Host "        -> Baixando..." -ForegroundColor Cyan
    try {
        Baixar-ComProgresso -Url $Url -Destino $Destino -Nome $Nome -Indice $Indice -Total $Total

        Write-Host "        -> Instalando silenciosamente..." -ForegroundColor Yellow
        Mostrar-Progresso -Indice $Indice -Total $Total -Nome $Nome -Fase "Instalando..." -FracaoItem 0.5 -Detalhe ""

        if ($Destino -like "*.msi") {
            $Processo = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$Destino`" $Argumentos" -PassThru
        } else {
            $Processo = Start-Process -FilePath $Destino -ArgumentList $Argumentos -PassThru
        }
        $null = $Processo.Handle   # garante leitura do ExitCode
        Aguardar-Processo -Processo $Processo -Nome $Nome -Fase "Instalando..." -FracaoInicial 0.5 -Indice $Indice -Total $Total
        Mostrar-Progresso -Indice $Indice -Total $Total -Nome $Nome -Fase "Concluído" -FracaoItem 1 -Detalhe ""

        if ($Processo.ExitCode -eq 0 -or $Processo.ExitCode -eq 3010) {
            Write-Host "        [+] Instalado com sucesso!" -ForegroundColor Green
            return "OK"
        } else {
            Write-Host "        [!] Finalizou com o código de saída: $($Processo.ExitCode)" -ForegroundColor Yellow
            return "Código $($Processo.ExitCode)"
        }
    } catch {
        Write-Host "        [-] Falha: $_" -ForegroundColor Red
        return "FALHA"
    } finally {
        if (Test-Path $Destino) { Remove-Item $Destino -Force -ErrorAction SilentlyContinue }
    }
}

function Instalar-ViaWinget {
    param (
        [string]$Nome,
        [string]$Id,
        [int]$Indice = 1,
        [int]$Total = 1
    )

    Write-Host "  [$Indice/$Total] $Nome (winget)" -ForegroundColor White
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "        [-] WinGet não encontrado. Pulando." -ForegroundColor Red
        return "SEM WINGET"
    }

    Write-Host "        -> Baixando e instalando via WinGet..." -ForegroundColor Cyan
    $Argumentos = "install --id $Id --exact --silent --accept-source-agreements --accept-package-agreements --disable-interactivity"
    $Processo = Start-Process -FilePath "winget" -ArgumentList $Argumentos -WindowStyle Hidden -PassThru
    $null = $Processo.Handle
    Aguardar-Processo -Processo $Processo -Nome $Nome -Fase "Baixando e instalando (winget)..." -FracaoInicial 0 -Indice $Indice -Total $Total
    Mostrar-Progresso -Indice $Indice -Total $Total -Nome $Nome -Fase "Concluído" -FracaoItem 1 -Detalhe ""

    # 0 = instalado | -1978335189 (0x8A15002B) = já instalado / sem atualização
    if ($Processo.ExitCode -eq 0 -or $Processo.ExitCode -eq -1978335189) {
        Write-Host "        [+] Instalado / já presente." -ForegroundColor Green
        return "OK"
    } else {
        Write-Host "        [!] WinGet finalizou com o código: $($Processo.ExitCode)" -ForegroundColor Yellow
        return "Código $($Processo.ExitCode)"
    }
}

function Menu-InstalacaoEssenciais {
    Clear-Host
    Write-Host "  ========================================================================" -ForegroundColor Magenta
    Write-Host "                  DOWNLOAD E INSTALAÇÃO DE PROGRAMAS ESSENCIAIS           " -ForegroundColor Magenta
    Write-Host "  ========================================================================" -ForegroundColor Magenta
    Write-Host "  Barra superior : progresso GERAL de todos os programas" -ForegroundColor DarkGray
    Write-Host "  Barra inferior : progresso UNIFICADO do programa atual (download + instalação)" -ForegroundColor DarkGray
    Write-Host ""

    $ProgressoOriginal = $ProgressPreference
    $ProgressPreference = 'Continue'

    # Lista de programas: Tipo "url" (download direto) ou "winget"
    $Programas = @(
        @{ Tipo = "url";    Nome = "Google Chrome";              Url = "https://dl.google.com/chrome/install/latest/chrome_installer.exe"; Arquivo = "chrome_installer.exe"; Args = "/silent /install" },
        @{ Tipo = "url";    Nome = "AnyDesk";                    Url = "https://download.anydesk.com/AnyDesk.exe"; Arquivo = "AnyDesk.exe"; Args = "--install `"${env:ProgramFiles(x86)}\AnyDesk`" --start-with-win --silent" },
        @{ Tipo = "url";    Nome = "WinRAR (x64)";               Url = "https://www.rarlab.com/rar/winrar-x64-701.exe"; Arquivo = "winrar-setup.exe"; Args = "/S" },
        @{ Tipo = "url";    Nome = "Java JRE (Temurin 17 LTS)";  Url = "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.10%2B7/OpenJDK17U-jre_x64_windows_hotspot_17.0.10_7.msi"; Arquivo = "java_installer.msi"; Args = "/qn /norestart" },
        @{ Tipo = "url";    Nome = "Visual C++ 2015-2022 (x64)"; Url = "https://aka.ms/vs/17/release/vc_redist.x64.exe"; Arquivo = "vc_redist.x64.exe"; Args = "/install /quiet /norestart" },
        @{ Tipo = "url";    Nome = "Visual C++ 2015-2022 (x86)"; Url = "https://aka.ms/vs/17/release/vc_redist.x86.exe"; Arquivo = "vc_redist.x86.exe"; Args = "/install /quiet /norestart" },
        @{ Tipo = "url";    Nome = ".NET Framework 4.8 Runtime"; Url = "https://download.visualstudio.microsoft.com/download/pr/0147ab5c-4d7b-4a4b-a406-5e48d8bda821/5672c67de6ced7177e1008d522933440/ndp48-x86-x64-allos-enu.exe"; Arquivo = "ndp48.exe"; Args = "/q /norestart" },
        @{ Tipo = "url";    Nome = "DirectX End-User Runtime";   Url = "https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe"; Arquivo = "dxwebsetup.exe"; Args = "/Q" },
        @{ Tipo = "winget"; Nome = "Adobe Acrobat Reader (64-bit)"; Id = "Adobe.Acrobat.Reader.64-bit" },
        @{ Tipo = "winget"; Nome = "VLC Media Player";           Id = "VideoLAN.VLC" },
        @{ Tipo = "winget"; Nome = "7-Zip";                      Id = "7zip.7zip" }
    )

    $Total = $Programas.Count
    $Resultados = @()
    $InicioGeral = Get-Date

    for ($i = 0; $i -lt $Total; $i++) {
        $P = $Programas[$i]
        $Indice = $i + 1

        if ($P.Tipo -eq "winget") {
            $Status = Instalar-ViaWinget -Nome $P.Nome -Id $P.Id -Indice $Indice -Total $Total
        } else {
            $Status = Baixar-E-Instalar -Nome $P.Nome -Url $P.Url -NomeArquivo $P.Arquivo -Argumentos $P.Args -Indice $Indice -Total $Total
        }
        $Resultados += [PSCustomObject]@{ Programa = $P.Nome; Resultado = $Status }
        Write-Host ""
    }

    Write-Progress -Id 1 -Activity "Concluído" -Completed
    Write-Progress -Id 0 -Activity "Concluído" -Completed
    $ProgressPreference = $ProgressoOriginal

    # Resumo final
    $Duracao = (Get-Date) - $InicioGeral
    Write-Host "  ========================================================================" -ForegroundColor Magenta
    Write-Host ("   RESUMO - tempo total {0:hh\:mm\:ss}" -f $Duracao) -ForegroundColor Magenta
    Write-Host "  ========================================================================" -ForegroundColor Magenta
    foreach ($R in $Resultados) {
        $Cor = if ($R.Resultado -eq "OK") { "Green" } elseif ($R.Resultado -eq "FALHA" -or $R.Resultado -eq "SEM WINGET") { "Red" } else { "Yellow" }
        Write-Host ("   {0,-34} {1}" -f $R.Programa, $R.Resultado) -ForegroundColor $Cor
    }

    Pausar-Retorno
}

# Loop Principal da Interface
do {
    Desenhar-Cabecalho
    Write-Host "  [1]  Menu de Reparo Completo (CHKDSK + SFC + DISM)" -ForegroundColor White
    Write-Host "  [2]  Instalar Softwares Base (Chrome, AnyDesk, WinRAR, Java, VC++, .NET, DirectX, Reader, VLC, 7-Zip)" -ForegroundColor White
    Write-Host "  [3]  Configuração e Ativação KMS do Office" -ForegroundColor White
    Write-Host "  [4]  Instalação Oficial do Office (ODT Microsoft)" -ForegroundColor White
    Write-Host "  [5]  Win11Debloat (geworkm/Win11Debloat)" -ForegroundColor White
    Write-Host "  [6]  BLOATWARES (Remoção Unificada + Bloqueio em 2o Plano)" -ForegroundColor White
    Write-Host ""
    Write-Host "  [0]  Sair do Sistema" -ForegroundColor Red
    Write-Host "  ------------------------------------------------------------------------" -ForegroundColor Gray

    $Escolha = Read-Host "  Selecione uma opção [0-6]"

    switch ($Escolha) {
        "1" {
            Menu-Reparo
        }
        "2" {
            Menu-InstalacaoEssenciais
        }
        "3" {
            Clear-Host
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host "          CONFIGURAÇÃO E ATIVAÇÃO KMS DO OFFICE           " -ForegroundColor Cyan
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host ""

            # 1. Localização do diretório de instalação
            $caminhos = @(
                "$env:ProgramFiles\Microsoft Office\Office16",
                "${env:ProgramFiles(x86)}\Microsoft Office\Office16",
                "$env:ProgramFiles\Microsoft Office\Office15",
                "${env:ProgramFiles(x86)}\Microsoft Office\Office15"
            )

            $officePath = $caminhos | Where-Object { Test-Path (Join-Path $_ "ospp.vbs") } | Select-Object -First 1

            if (-not $officePath) {
                Write-Host "[-] Pasta de execução ospp.vbs não encontrada." -ForegroundColor Red
                Pausar-Retorno
                break
            }

            Write-Host "[+] Diretório do Office: $officePath" -ForegroundColor Green
            Push-Location -Path $officePath

            # 2. Registro dos certificados de licença Volume disponíveis
            $licensesDir = "..\root\Licenses16"
            if (Test-Path $licensesDir) {
                Write-Host "-> Processando certificados de licença por Volume..." -ForegroundColor Cyan
                $certificados = Get-ChildItem -Path $licensesDir -Filter "*proplus*.xrm-ms" -ErrorAction SilentlyContinue

                if ($certificados) {
                    foreach ($cert in $certificados) {
                        cscript //nologo ospp.vbs /inslic:"$($cert.FullName)" | Out-Null
                    }
                    Write-Host "[+] Certificados instalados." -ForegroundColor Green
                } else {
                    Write-Host "[!] Nenhum certificado VL ProPlus encontrado em Licenses16." -ForegroundColor Yellow
                    Write-Host "    Nota: Versões Retail (O365) requerem login de conta ou licença de canal Volume." -ForegroundColor DarkGray
                }
            }

            # 3. Definição do host KMS corporativo e ativação
            Write-Host ""
            $kmsHost = Read-Host "  Informe o servidor KMS (ou pressione ENTER para autodescoberta DNS)"
            if (-not [string]::IsNullOrWhiteSpace($kmsHost)) {
                Write-Host "-> Definindo host KMS: $kmsHost" -ForegroundColor Cyan
                cscript //nologo ospp.vbs /sethst:$kmsHost
            }

            Write-Host "-> Solicitando ativação..." -ForegroundColor Cyan
            cscript //nologo ospp.vbs /act

            # 4. Status final
            Write-Host ""
            Write-Host "-> Status das licenças no sistema:" -ForegroundColor Cyan
            Write-Host "----------------------------------------------------------" -ForegroundColor Gray
            cscript //nologo ospp.vbs /dstatus
            Write-Host "----------------------------------------------------------" -ForegroundColor Gray

            Pop-Location
            Pausar-Retorno
        }
        "4" {
            Clear-Host
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host "              INSTALAÇÃO DO PACOTE OFFICE (ODT)           " -ForegroundColor Cyan
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host ""

            $WorkDir = "C:\OfficeInstall"
            if (!(Test-Path -Path $WorkDir)) { New-Item -ItemType Directory -Path $WorkDir | Out-Null }

            $OdtUrl = "https://download.microsoft.com/download/2/7/A/27AF1BE6-DD20-4CB4-B154-EBAB8A7D4A7E/officedeploymenttool_17830-20162.exe"
            $DestinoOdt = "$WorkDir\odt.exe"

            # Download com barra de progresso e MBs em tempo real
            Write-Host "Baixando o instalador do Office..." -ForegroundColor Cyan
            $WebClient = New-Object System.Net.WebClient
            $Global:TempoInicio = Get-Date

            Register-ObjectEvent -InputObject $WebClient -EventName DownloadProgressChanged -Action {
                $BaixadoMB  = [Math]::Round($EventArgs.BytesReceived / 1MB, 2)
                $TotalMB    = [Math]::Round($EventArgs.TotalBytesToReceive / 1MB, 2)
                $Porcentagem = $EventArgs.ProgressPercentage
                $SegundosDecorridos = (Get-Date) - $Global:TempoInicio

                if ($Porcentagem -gt 0) {
                    $SegundosTotais = $SegundosDecorridos.TotalSeconds * (100 / $Porcentagem)
                    $Restantes = [Math]::Max(0, [int]($SegundosTotais - $SegundosDecorridos.TotalSeconds))
                    $TempoStr = [TimeSpan]::FromSeconds($Restantes).ToString("mm\:ss")
                } else { $TempoStr = "Calculando..." }

                Write-Progress -Activity "Baixando ODT" -Status "Baixados: $BaixadoMB MB de $TotalMB MB ($Porcentagem%) - Restante: $TempoStr" -PercentComplete $Porcentagem
            } | Out-Null

            $WebClient.DownloadFile([Uri]$OdtUrl, $DestinoOdt)
            Write-Progress -Activity "Baixando ODT" -Completed
            Unregister-Event -SourceIdentifier "WebClient.DownloadProgressChanged" -ErrorAction SilentlyContinue

            # Extração dos arquivos do ODT
            Write-Host "Extraindo arquivos de configuração..." -ForegroundColor Cyan
            Start-Process -FilePath $DestinoOdt -ArgumentList "/extract:$WorkDir /quiet" -Wait

            # Cria o arquivo de configuração para PT-BR
            $ConfigFile = @"
<Configuration>
  <Add OfficeClientEdition="64" Channel="Current" Culture="pt-BR">
    <Product ID="O365ProPlusRetail">
      <Language ID="pt-BR" />
      <ExcludeApp ID="Groove" />
      <ExcludeApp ID="Teams" />
    </Product>
  </Add>
  <Display Level="Full" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="1" />
</Configuration>
"@
            Set-Content -Path "$WorkDir\configuration.xml" -Value $ConfigFile

            # Inicia o download e a instalação dos componentes do Office
            Write-Host "Iniciando a instalação oficial do Office em Português..." -ForegroundColor Green
            Start-Process -FilePath "$WorkDir\setup.exe" -ArgumentList "/configure $WorkDir\configuration.xml" -Wait

            Pausar-Retorno
        }
        "5" {
            Clear-Host
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host "                 WIN11DEBLOAT (geworkm/Win11Debloat)      " -ForegroundColor Cyan
            Write-Host "==========================================================" -ForegroundColor Cyan
            Write-Host ""

            # =================================================================
            # MÓDULO 05 - WIN11DEBLOAT (fork em github.com/geworkm/Win11Debloat)
            # O projeto tem vários arquivos, então baixa o repositório inteiro (ZIP).
            # =================================================================
            $Debloat_Url     = "https://github.com/geworkm/Win11Debloat/archive/refs/heads/master.zip"
            $Debloat_ZipPath = Join-Path $env:TEMP "Win11Debloat.zip"
            $Debloat_Pasta   = Join-Path $env:TEMP "Win11Debloat"

            try {
                if (Test-Path $Debloat_Pasta) { Remove-Item $Debloat_Pasta -Recurse -Force -ErrorAction SilentlyContinue }

                Write-Host "-> Baixando Win11Debloat do GitHub (geworkm)..." -ForegroundColor Cyan
                Invoke-WebRequest -Uri $Debloat_Url -OutFile $Debloat_ZipPath -UseBasicParsing -ErrorAction Stop

                Write-Host "-> Extraindo arquivos..." -ForegroundColor Cyan
                Expand-Archive -Path $Debloat_ZipPath -DestinationPath $Debloat_Pasta -Force -ErrorAction Stop
                Get-ChildItem -Path $Debloat_Pasta -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

                $Debloat_Script = Get-ChildItem -Path $Debloat_Pasta -Recurse -Filter "Win11Debloat.ps1" | Select-Object -First 1
                if (-not $Debloat_Script) { throw "Win11Debloat.ps1 não encontrado no pacote baixado." }

                Write-Host "[+] Iniciando Win11Debloat (aguarde a janela fechar para voltar ao menu)..." -ForegroundColor Green
                Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($Debloat_Script.FullName)`"" -Wait
                Write-Host "[+] Win11Debloat finalizado." -ForegroundColor Green
            } catch {
                Write-Host "[-] Falha ao executar Win11Debloat: $_" -ForegroundColor Red
            } finally {
                if (Test-Path $Debloat_ZipPath) { Remove-Item $Debloat_ZipPath -Force -ErrorAction SilentlyContinue }
            }

            Pausar-Retorno
        }
        "6" {
            # =================================================================
            # MÓDULO 06 - BLOATWARES (REMOÇÃO UNIFICADA)
            # Une as 4 rotinas: lista protegida ($manter), listas exatas,
            # curingas, remoção usuário atual + todos os usuários +
            # provisionados, bloqueio de apps em 2o plano e monitor Matrix.
            # =================================================================

            # Guarda as cores/progresso originais para restaurar ao sair
            $Bloat_CorFundoOrig = $Host.UI.RawUI.BackgroundColor
            $Bloat_CorFonteOrig = $Host.UI.RawUI.ForegroundColor
            $Bloat_ProgressOrig = $ProgressPreference
            $ProgressPreference = 'SilentlyContinue'   # evita barra do Appx sobrepor o monitor

            # Terminal Matrix (Fundo Preto / Fonte Verde)
            $Host.UI.RawUI.BackgroundColor = "Black"
            $Host.UI.RawUI.ForegroundColor = "Green"
            Clear-Host

            # ---------------------------------------------
            # MOTOR GRÁFICO MATRIX & MONITORING ENGINE
            # ---------------------------------------------
            function Show-ComplexGraph {
                param (
                    [string]$StepTitle,
                    [int]$Percent,
                    [int]$Counter
                )

                $chars = @(' ', '.', ':', '-', '=', '+', '*', '%', '#', '@')
                $matrixChars = @('0','1','X','Y','Z','7','9','A','B','C','D','E','F','@','#','$','%','&','*','<','>','/','?','!','=')

                $waveCPU = ""; $waveRAM = ""; $waveFREQ = ""; $waveDATA = ""
                for ($i = 0; $i -lt 36; $i++) {
                    $idx1 = [Math]::Abs([Math]::Sin(($Counter + $i) * 0.3)) * 9
                    $idx2 = [Math]::Abs([Math]::Cos(($Counter + $i) * 0.2)) * 9
                    $idx3 = [Math]::Abs([Math]::Sin(($Counter + $i) * 0.5)) * 9
                    $idx4 = [Math]::Abs([Math]::Cos(($Counter + $i) * 0.4)) * 9

                    $waveCPU  += $chars[[Math]::Floor($idx1)]
                    $waveRAM  += $chars[[Math]::Floor($idx2)]
                    $waveFREQ += $chars[[Math]::Floor($idx3)]
                    $waveDATA += $chars[[Math]::Floor($idx4)]
                }

                $matrixLine1 = ""; $matrixLine2 = ""; $matrixLine3 = ""; $matrixLine4 = ""
                for ($j = 0; $j -lt 36; $j++) {
                    $matrixLine1 += $matrixChars[(Get-Random -Max $matrixChars.Count)]
                    $matrixLine2 += $matrixChars[(Get-Random -Max $matrixChars.Count)]
                    $matrixLine3 += $matrixChars[(Get-Random -Max $matrixChars.Count)]
                    $matrixLine4 += $matrixChars[(Get-Random -Max $matrixChars.Count)]
                }

                $filled = [Math]::Floor($Percent / 4)
                if ($filled -gt 25) { $filled = 25 }
                $empty = 25 - $filled
                $bar = "[" + ("#" * $filled) + ("-" * $empty) + "]"

                $randHex1 = "{0:X4}:{1:X4}:{2:X4}" -f (Get-Random -Max 65535), (Get-Random -Max 65535), (Get-Random -Max 65535)
                $randHex2 = "{0:X4}:{1:X4}:{2:X4}" -f (Get-Random -Max 65535), (Get-Random -Max 65535), (Get-Random -Max 65535)

                $ledState = if ($Counter % 2 -eq 0) { "[*] ONLINE" } else { "[o] BUSY  " }

                $displayTitle = $StepTitle
                if ($displayTitle.Length -gt 34) {
                    $displayTitle = $displayTitle.Substring(0, 31) + "..."
                } else {
                    $displayTitle = $displayTitle.PadRight(34)
                }
                $percText = "$Percent%".PadLeft(4)

                [Console]::SetCursorPosition(0, 0)

                Write-Host "=========================================================================" -ForegroundColor DarkGreen
                Write-Host "| [GEWORK CYBER-MONITOR v6.0]                           $ledState |" -ForegroundColor Green
                Write-Host "=========================================================================" -ForegroundColor DarkGreen
                Write-Host "| TÁTICA: $displayTitle | PROG: $bar $percText |" -ForegroundColor Yellow
                Write-Host "|-----------------------------------------------------------------------|" -ForegroundColor DarkGreen
                Write-Host "| MEM-STREAM : 0x$randHex1 -> 0x$randHex2   |" -ForegroundColor DarkCyan
                Write-Host "|-----------------------------------------------------------------------|" -ForegroundColor DarkGreen
                Write-Host "| [CPU ALPHA]   : |$waveCPU| |" -ForegroundColor Green
                Write-Host "| [RAM BUFFER]  : |$waveRAM| |" -ForegroundColor DarkGreen
                Write-Host "| [FREQ BUS HZ] : |$waveFREQ| |" -ForegroundColor Cyan
                Write-Host "| [SIGNAL DATA] : |$waveDATA| |" -ForegroundColor DarkGreen
                Write-Host "|-----------------------------------------------------------------------|" -ForegroundColor DarkGreen
                Write-Host "| [MATRIX CODE 1]: |$matrixLine1| |" -ForegroundColor Green
                Write-Host "| [MATRIX CODE 2]: |$matrixLine2| |" -ForegroundColor DarkGreen
                Write-Host "| [MATRIX CODE 3]: |$matrixLine3| |" -ForegroundColor Green
                Write-Host "| [MATRIX CODE 4]: |$matrixLine4| |" -ForegroundColor DarkGreen
                Write-Host "|-----------------------------------------------------------------------|" -ForegroundColor DarkGreen
                Write-Host "| STATUS   : SYSTEM OPTIMIZING IN PROGRESS...                           |" -ForegroundColor Green
                Write-Host "=========================================================================" -ForegroundColor DarkGreen
            }

            # ---------------------------------------------
            # APPS PROTEGIDOS (NUNCA SERÃO REMOVIDOS)
            # ---------------------------------------------
            $Bloat_Manter = @(
                "Microsoft.LanguageExperiencePackpt-BR",
                "Microsoft.MicrosoftEdge.Stable",
                "Microsoft.StorePurchaseApp",
                "Microsoft.VP9VideoExtensions",
                "Microsoft.WebMediaExtensions",
                "Microsoft.WebpImageExtension",
                "Microsoft.WindowsStore",
                "Microsoft.DesktopAppInstaller"        # WinGet
            )

            # ---------------------------------------------
            # LISTA UNIFICADA (sem duplicatas)
            # Curingas (*) onde os scripts originais usavam curinga.
            # ---------------------------------------------
            $Bloat_Lista = @(
                # Cortana / Copilot / Bing
                "*Cortana*",
                "Microsoft.549981C3F5F10",             # Cortana
                "*Copilot*",
                "Microsoft.BingSearch",
                "*BingNews*",
                "*BingFinance*",
                "*BingSports*",
                "*BingWeather*",                       # Clima

                # Xbox
                "*XboxApp*",
                "*XboxGameOverlay*",
                "*XboxGamingOverlay*",                 # Xbox Game Bar
                "*XboxIdentityProvider*",
                "*XboxSpeechToTextOverlay*",
                "Microsoft.Xbox.TCUI",
                "*GamingApp*",

                # Office / Produtividade / Comunicação
                "*OfficeHub*",                         # Get Office / Office
                "*Microsoft365*",
                "*Office.OneNote*",                    # OneNote
                "*Todos*",
                "*PowerAutomateDesktop*",
                "*SkypeApp*",                          # Skype
                "*People*",                            # Pessoas
                "microsoft.windowscommunicationsapps", # Email e Calendário

                # Ajuda / Dicas / Feedback / Backup
                "*GetHelp*",                           # Obter Ajuda
                "*Getstarted*",                        # Dicas
                "*FeedbackHub*",
                "*WindowsBackup*",

                # Mídia / Jogos / Redes sociais
                "*ZuneMusic*",                         # Groove / Reprodutor antigo
                "*ZuneVideo*",
                "*SolitaireCollection*",               # Solitaire
                "*Clipchamp*",
                "*Spotify*",
                "*Disney*",
                "*TikTok*",
                "*Facebook*",
                "*Instagram*",

                # 3D / Realidade Mista
                "*Microsoft3DViewer*",                 # Visualizador 3D
                "Microsoft.MSPaint",                   # Paint 3D
                "*MixedReality.Portal*",               # Portal do Mixed Reality

                # Apps do sistema
                "*YourPhone*",                         # Vincular ao Celular
                "*WindowsMaps*",                       # Mapas
                "Microsoft.Wallet",
                "Microsoft.Windows.DevHome",
                "Microsoft.ScreenSketch",              # Captura e Esboço
                "Microsoft.Windows.Photos",            # Fotos
                "Microsoft.WindowsAlarms",             # Alarmes e Relógio
                "Microsoft.WindowsCalculator",         # Calculadora
                "Microsoft.WindowsCamera",             # Câmera
                "Microsoft.WindowsSoundRecorder"       # Gravador de Som
            )

            $Bloat_Removidos  = New-Object System.Collections.Generic.List[string]
            $Bloat_Falhas     = New-Object System.Collections.Generic.List[string]
            $Bloat_Protegidos = New-Object System.Collections.Generic.List[string]

            # ---------------------------------------------
            # ETAPA 1: LEITURA DA IMAGEM DO SISTEMA
            # ---------------------------------------------
            Show-ComplexGraph -StepTitle "Lendo pacotes provisionados..." -Percent 5 -Counter 1
            $Bloat_Provisionados = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)

            # ---------------------------------------------
            # ETAPA 2: REMOÇÃO DOS BLOATWARES
            # ---------------------------------------------
            $Bloat_Total = $Bloat_Lista.Count
            $Bloat_Idx = 0

            foreach ($Bloat_Padrao in $Bloat_Lista) {
                $Bloat_Idx++
                $Bloat_Perc = 10 + [int](($Bloat_Idx / $Bloat_Total) * 75)
                Show-ComplexGraph -StepTitle ("Expurgando: " + $Bloat_Padrao.Replace("*", "")) -Percent $Bloat_Perc -Counter ($Bloat_Idx + 1)

                # 2.1 Pacotes instalados (usuário atual + todos os usuários)
                $Bloat_Pacotes = @(Get-AppxPackage -Name $Bloat_Padrao -ErrorAction SilentlyContinue) +
                                 @(Get-AppxPackage -AllUsers -Name $Bloat_Padrao -ErrorAction SilentlyContinue)
                $Bloat_Pacotes = @($Bloat_Pacotes | Where-Object { $_ } | Sort-Object PackageFullName -Unique)

                foreach ($Bloat_Pkg in $Bloat_Pacotes) {
                    if ($Bloat_Pkg.Name -in $Bloat_Manter) { $Bloat_Protegidos.Add($Bloat_Pkg.Name); continue }
                    if ($Bloat_Pkg.NonRemovable) { continue }

                    try {
                        # Tenta remover de todos os perfis
                        Remove-AppxPackage -Package $Bloat_Pkg.PackageFullName -AllUsers -ErrorAction Stop
                        $Bloat_Removidos.Add($Bloat_Pkg.Name)
                    } catch {
                        try {
                            # Fallback: remove só do usuário atual (evita 0x80070002 do -AllUsers)
                            Remove-AppxPackage -Package $Bloat_Pkg.PackageFullName -ErrorAction Stop
                            $Bloat_Removidos.Add($Bloat_Pkg.Name)
                        } catch {
                            # Ignora registro órfão (0x80070002); registra as demais falhas
                            if ($_.Exception.Message -notmatch "0x80070002") { $Bloat_Falhas.Add($Bloat_Pkg.Name) }
                        }
                    }
                }

                # 2.2 Pacotes provisionados (impede reinstalação em novos usuários)
                foreach ($Bloat_Prov in ($Bloat_Provisionados | Where-Object { $_.DisplayName -like $Bloat_Padrao })) {
                    if ($Bloat_Prov.DisplayName -in $Bloat_Manter) { $Bloat_Protegidos.Add($Bloat_Prov.DisplayName); continue }
                    try {
                        Remove-AppxProvisionedPackage -Online -PackageName $Bloat_Prov.PackageName -ErrorAction Stop | Out-Null
                        $Bloat_Removidos.Add("$($Bloat_Prov.DisplayName) (provisionado)")
                    } catch {
                        $Bloat_Falhas.Add("$($Bloat_Prov.DisplayName) (provisionado)")
                    }
                }
            }

            # ---------------------------------------------
            # ETAPA 3: BLOQUEIO DE APPS EM SEGUNDO PLANO
            # ---------------------------------------------
            Show-ComplexGraph -StepTitle "Bloqueando Apps em 2o Plano..." -Percent 90 -Counter ($Bloat_Idx + 5)

            $bgPathPolicy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy"
            if (-not (Test-Path $bgPathPolicy)) { New-Item -Path $bgPathPolicy -Force | Out-Null }
            Set-ItemProperty -Path $bgPathPolicy -Name "LetAppsRunInBackground" -Value 2 -Type DWord -ErrorAction SilentlyContinue

            $bgPathUser = "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications"
            if (-not (Test-Path $bgPathUser)) { New-Item -Path $bgPathUser -Force | Out-Null }
            Set-ItemProperty -Path $bgPathUser -Name "GlobalUserDisabled" -Value 1 -Type DWord -ErrorAction SilentlyContinue

            Start-Sleep -Milliseconds 500

            # ---------------------------------------------
            # ETAPA 4: FINALIZAÇÃO E RELATÓRIO
            # ---------------------------------------------
            Show-ComplexGraph -StepTitle "Limpeza de Bloatwares concluida" -Percent 100 -Counter ($Bloat_Idx + 10)

            $Bloat_RemovidosUnicos  = @($Bloat_Removidos  | Sort-Object -Unique)
            $Bloat_FalhasUnicas     = @($Bloat_Falhas     | Sort-Object -Unique)
            $Bloat_ProtegidosUnicos = @($Bloat_Protegidos | Sort-Object -Unique)

            [Console]::SetCursorPosition(0, 20)
            Write-Host "=========================================================================" -ForegroundColor Green
            Write-Host "       [SYSTEM OPTIMIZED] REMOÇÃO DE BLOATWARES CONCLUÍDA.              " -ForegroundColor Green
            Write-Host "=========================================================================" -ForegroundColor Green
            Write-Host "  Pacotes removidos  : $($Bloat_RemovidosUnicos.Count)" -ForegroundColor Green
            Write-Host "  Protegidos/mantidos: $($Bloat_ProtegidosUnicos.Count)" -ForegroundColor DarkCyan
            Write-Host "  Falhas             : $($Bloat_FalhasUnicas.Count)" -ForegroundColor $(if ($Bloat_FalhasUnicas.Count) { "Yellow" } else { "Green" })
            foreach ($Bloat_F in $Bloat_FalhasUnicas) {
                Write-Host "    [!] $Bloat_F" -ForegroundColor DarkGray
            }
            Write-Host "  Apps em 2o plano   : BLOQUEADOS (política + usuário)" -ForegroundColor Green
            Write-Host "  Reinicie o sistema para aplicar todas as alterações." -ForegroundColor Yellow

            Pausar-Retorno

            # Restaura cores e progresso originais do menu
            $Host.UI.RawUI.BackgroundColor = $Bloat_CorFundoOrig
            $Host.UI.RawUI.ForegroundColor = $Bloat_CorFonteOrig
            $ProgressPreference = $Bloat_ProgressOrig
        }
        "0" {
            Clear-Host
            Write-Host "Finalizando sessão..." -ForegroundColor Green
            Start-Sleep -Seconds 1
            Exit
        }
        default {
            Write-Host "Opção inválida! Pressione qualquer tecla para tentar novamente..." -ForegroundColor Red
            [void][System.Console]::ReadKey($true)
        }
    }
} while ($Escolha -ne "0")
