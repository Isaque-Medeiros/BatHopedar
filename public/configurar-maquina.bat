@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
title BATFASTDB4 - Configuracao Automatizada (Refresh TOTVS)

set "BAT_SELF=%~f0"

:: Verifica se esta rodando como Administrador; se nao, solicita elevacao (UAC)
net session >nul 2>&1
if errorlevel 1 (
    echo.
    echo   [INFO] Este script precisa rodar como Administrador.
    echo   Solicitando permissao do Windows ^(UAC^)...
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:BAT_SELF -Verb RunAs"
    if errorlevel 1 (
        echo.
        echo   [ERRO] Permissao negada. Clique com o botao direito e escolha
        echo          "Executar como administrador".
        pause
        exit /b 1
    )
    exit /b 0
)

set "TMP_PS1=%TEMP%\configurar_maquina_%RANDOM%_%RANDOM%.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:BAT_SELF,[Text.UTF8Encoding]::new($false)); $m='::' + ' __PS1_SETUP_START__'; $i=$c.LastIndexOf($m); if($i -lt 0){Write-Error 'Marcador interno nao encontrado.'; exit 1}; $s=$c.Substring($i+$m.Length); [IO.File]::WriteAllText($env:TMP_PS1,$s,[Text.UTF8Encoding]::new($true))"

if errorlevel 1 (
    echo.
    echo   [ERRO] Nao foi possivel preparar o assistente de configuracao.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TMP_PS1%"
set "EXIT_CODE=%ERRORLEVEL%"

if exist "%TMP_PS1%" del /q "%TMP_PS1%" >nul 2>&1

exit /b %EXIT_CODE%

:: __PS1_SETUP_START__
# ==============================================================================
# BATFASTDB4 - Configuracao Automatizada de Maquinas (Refresh TOTVS)
# Compativel com Windows PowerShell 5.1 | Execucao como Administrador
# Nenhuma senha ou chave e salva no codigo ou em disco.
# ==============================================================================

# === CONFIG_PATHS_START ===
$NetworkRoot       = '\\wds-infra'
$NetworkCheckPath  = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026'
$OfficeSetupExe    = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\11 - Office 2013 Standard\Office Standard 2013 with SP1\64 bits\setup.exe'
$BeyondSourceDir   = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\BeyondTrust\BeyondTrust\BeyondTrust\Agente Beyond 0909'
$VisioSetupExe     = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\Visio\Visio Standard 2013\Visio Standard 2013\setup.exe'
$ProjectSetupExe   = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\12 - Project Standard 2013 with SP1\64 bits\setup.exe'
$PrinterServer     = '\\10.171.59.83'
$MaxRetries        = 5
$RetryWaitSeconds  = 5
# === CONFIG_PATHS_END ===

$ErrorActionPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {}

$script:LogLines = New-Object 'System.Collections.Generic.List[string]'
$script:Results = New-Object 'System.Collections.Generic.List[object]'
$script:MountedShares = New-Object 'System.Collections.Generic.List[string]'
$script:NetUser = $null
$script:NetSecurePass = $null
$script:NeedsReboot = $false

$hostname = $env:COMPUTERNAME
$serialBios = 'N/D'
try {
    $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
    if ($null -ne $bios -and -not [string]::IsNullOrWhiteSpace($bios.SerialNumber)) {
        $serialBios = $bios.SerialNumber.Trim()
    }
} catch {}

function Write-InfoLog {
    param(
        [string]$Text = '',
        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )
    Write-Host $Text -ForegroundColor $Color
    $stamp = (Get-Date).ToString('HH:mm:ss')
    $script:LogLines.Add('[' + $stamp + '] ' + $Text) | Out-Null
}

function Add-Result {
    param(
        [string]$Task,
        [string]$Status,
        [string]$Detail
    )
    $script:Results.Add([PSCustomObject]@{
        Task   = $Task
        Status = $Status
        Detail = $Detail
    }) | Out-Null
}

function Show-Banner {
    param(
        [int]$Percent = -1,
        [string]$StepLabel = ''
    )
    try { Clear-Host } catch {}
    Write-Host '========================================================================' -ForegroundColor Cyan
    Write-Host '   BATFASTDB4 - CONFIGURACAO AUTOMATIZADA (REFRESH TOTVS)' -ForegroundColor Cyan
    Write-Host ('   Maquina: ' + $hostname + '  |  Serial BIOS: ' + $serialBios + '  |  Modo: Administrador') -ForegroundColor DarkCyan
    Write-Host '========================================================================' -ForegroundColor Cyan
    if ($Percent -ge 0) {
        $clamped = [Math]::Max(0, [Math]::Min(100, $Percent))
        $filled = [int][Math]::Floor($clamped / 5)
        $empty = 20 - $filled
        $bar = ('#' * $filled) + ('-' * $empty)
        Write-Host ''
        Write-Host ('  Progresso: [' + $bar + '] ' + ($clamped.ToString().PadLeft(3)) + '%   ' + $StepLabel) -ForegroundColor White
        Write-Host '------------------------------------------------------------------------' -ForegroundColor DarkGray
    }
    Write-Host ''
}

function Read-YesNo {
    param(
        [string]$Prompt,
        [bool]$DefaultYes = $false
    )
    $hint = if ($DefaultYes) { '[S/n]' } else { '[s/N]' }
    while ($true) {
        $ans = (Read-Host ('  ' + $Prompt + ' ' + $hint)).Trim()
        if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
        if ($ans -match '^(s|sim|y|yes)$') { return $true }
        if ($ans -match '^(n|nao|no)$') { return $false }
        Write-Host '  Digite S para Sim ou N para Nao.' -ForegroundColor DarkYellow
    }
}

function ConvertFrom-SecureToPlain {
    param([Security.SecureString]$Secure)
    if ($null -eq $Secure) { return $null }
    $ptr = [IntPtr]::Zero
    try {
        $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    } finally {
        if ($ptr -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
        }
    }
}

function Test-ColumnYes {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
    return ($Value.Trim() -match '(?i)^(sim|yes|instalar|manter)')
}

function Clear-BackgroundInstallers {
    Write-InfoLog '  [LIMPEZA] Encerrando processos de instalacao em segundo plano (msiexec / ose)...' DarkYellow
    & taskkill.exe /f /im msiexec.exe /t >$null 2>&1
    & taskkill.exe /f /im ose.exe /t >$null 2>&1
    try {
        $svc = Get-Service -Name msiserver -ErrorAction SilentlyContinue
        if ($null -ne $svc) {
            Restart-Service -Name msiserver -Force -ErrorAction SilentlyContinue
        }
    } catch {}
    Start-Sleep -Seconds 2
}

function Connect-ShareWithSavedCreds {
    param(
        [string]$ShareRoot,
        [string]$CheckPath
    )
    if (Test-Path -LiteralPath $CheckPath) {
        return $true
    }
    if ([string]::IsNullOrWhiteSpace($script:NetUser) -or $null -eq $script:NetSecurePass) {
        return $false
    }
    $plain = $null
    try {
        $plain = ConvertFrom-SecureToPlain $script:NetSecurePass
        & net.exe use $ShareRoot /delete /y >$null 2>&1
        $out = & net.exe use $ShareRoot ('/user:' + $script:NetUser) $plain /persistent:no 2>&1
        if ($LASTEXITCODE -eq 0) {
            if (-not ($script:MountedShares -contains $ShareRoot)) {
                $script:MountedShares.Add($ShareRoot) | Out-Null
            }
            Start-Sleep -Milliseconds 500
            if (Test-Path -LiteralPath $CheckPath) {
                return $true
            }
            return ($LASTEXITCODE -eq 0)
        } else {
            Write-InfoLog ('  [ERRO] Falha ao autenticar em ' + $ShareRoot + ': ' + ($out -join ' ')) Red
            return $false
        }
    } finally {
        $plain = $null
    }
}

function Request-NetworkLoginOnce {
    if (Test-Path -LiteralPath $NetworkCheckPath) {
        Write-InfoLog ('  [OK] Acesso liberado automaticamente em ' + $NetworkRoot) Green
        return $true
    }
    Write-Host ''
    Write-Host ('  A rede ' + $NetworkRoot + ' solicitou autenticacao.') -ForegroundColor Yellow
    Write-Host '  Informe seu usuario e senha UMA UNICA VEZ (nao sera gravado em disco).' -ForegroundColor Gray
    Write-Host ''
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $u = (Read-Host '  Usuario de rede (ex: DOMINIO\usuario ou email)').Trim()
        if ([string]::IsNullOrWhiteSpace($u)) {
            Write-Host '  Usuario vazio. Tentando cancelar autenticacao.' -ForegroundColor DarkYellow
            return $false
        }
        $p = Read-Host '  Senha de rede' -AsSecureString
        $script:NetUser = $u
        $script:NetSecurePass = $p
        Write-Host ('  Conectando em ' + $NetworkRoot + '...') -ForegroundColor DarkGray
        if (Connect-ShareWithSavedCreds -ShareRoot $NetworkRoot -CheckPath $NetworkCheckPath) {
            Write-InfoLog ('  [OK] Autenticado em ' + $NetworkRoot + ' com sucesso!') Green
            return $true
        }
        Write-Host ('  [AVISO] Tentativa ' + $attempt + '/3 falhou. Verifique usuario/senha ou VPN/rede.') -ForegroundColor Yellow
        $script:NetUser = $null
        $script:NetSecurePass = $null
    }
    return $false
}

function Invoke-InstallerWithRetry {
    param(
        [string]$Label,
        [string]$FilePath,
        [string]$ArgumentList,
        [string]$WorkingDirectory = ''
    )
    for ($try = 1; $try -le $MaxRetries; $try++) {
        Write-InfoLog ('  [' + $Label + '] Tentativa ' + $try + '/' + $MaxRetries + '...') Cyan
        try {
            $spArgs = @{
                FilePath = $FilePath
                Wait     = $true
                PassThru = $true
            }
            if (-not [string]::IsNullOrWhiteSpace($ArgumentList)) {
                $spArgs['ArgumentList'] = $ArgumentList
            }
            if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory) -and (Test-Path -LiteralPath $WorkingDirectory)) {
                $spArgs['WorkingDirectory'] = $WorkingDirectory
            }
            $proc = Start-Process @spArgs
            $code = [int]$proc.ExitCode
        } catch {
            $code = -1
            Write-InfoLog ('  [ERRO] Excecao ao executar ' + $Label + ': ' + $_.Exception.Message) Red
        }

        if ($code -eq 0) {
            Write-InfoLog ('  [OK] ' + $Label + ' concluido (codigo 0).') Green
            return 'OK'
        }
        if ($code -eq 3010 -or $code -eq 1641) {
            $script:NeedsReboot = $true
            Write-InfoLog ('  [OK] ' + $Label + ' concluido (codigo ' + $code + ' - reinicializacao pendente).') Green
            return 'REBOOT'
        }
        if ($code -eq 1602) {
            Write-InfoLog ('  [AVISO] Instalacao de ' + $Label + ' foi cancelada (codigo 1602).') Yellow
            if (-not (Read-YesNo ('Deseja tentar instalar ' + $Label + ' novamente?') $false)) {
                return 'CANCELADO'
            }
            continue
        }

        Write-InfoLog ('  [AVISO] ' + $Label + ' retornou erro (codigo ' + $code + ').') Yellow
        if ($code -eq 1618) {
            Write-InfoLog '  [INFO] Outra instalacao/atualizacao em segundo plano detectada (erro 1618).' Yellow
        }
        if ($try -lt $MaxRetries) {
            Clear-BackgroundInstallers
            Write-InfoLog ('  Aguardando ' + $RetryWaitSeconds + 's para tentar novamente...') DarkGray
            Start-Sleep -Seconds $RetryWaitSeconds
        } else {
            return ('FALHA (' + $code + ')')
        }
    }
    return 'FALHA'
}

function Get-BeyondTrustParamsFromFile {
    param([string]$Folder)
    $result = @{
        TenantId       = ''
        InstallationId = ''
        InstallationKey = ''
        ServiceUri     = ''
        GroupId        = ''
        Ic3Mode        = '1'
        FoundFile      = ''
    }
    $txtFiles = @(Get-ChildItem -LiteralPath $Folder -Filter '*.txt' -File -ErrorAction SilentlyContinue | Sort-Object -Property Name)
    $ordered = New-Object 'System.Collections.Generic.List[object]'
    foreach ($f in $txtFiles) {
        if ($f.Name -match '(?i)procedimento') { $ordered.Add($f) | Out-Null }
    }
    foreach ($f in $txtFiles) {
        if ($f.Name -notmatch '(?i)procedimento') { $ordered.Add($f) | Out-Null }
    }
    foreach ($file in $ordered) {
        $content = [IO.File]::ReadAllText($file.FullName, [Text.UTF8Encoding]::new($false))
        if ($content -match 'TENANTID\s*=\s*"([^"]+)"') {
            $result.TenantId = $Matches[1].Trim()
            $result.FoundFile = $file.Name
        }
        if ($content -match 'INSTALLATIONID\s*=\s*"([^"]+)"') { $result.InstallationId = $Matches[1].Trim() }
        if ($content -match 'INSTALLATIONKEY\s*=\s*"([^"]+)"') { $result.InstallationKey = $Matches[1].Trim() }
        if ($content -match 'SERVICEURI\s*=\s*"([^"]+)"') { $result.ServiceUri = $Matches[1].Trim() }
        if ($content -match 'GROUPID\s*=\s*"([^"]+)"') { $result.GroupId = $Matches[1].Trim() }
        if ($content -match 'IC3MODE\s*=\s*"?(\d+)"?') { $result.Ic3Mode = $Matches[1].Trim() }
        if (-not [string]::IsNullOrWhiteSpace($result.TenantId) -and -not [string]::IsNullOrWhiteSpace($result.InstallationKey)) {
            return $result
        }
    }
    return $result
}

function Find-ChromeExe {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
        (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
    )
    foreach ($c in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c)) {
            return $c
        }
    }
    return $null
}

# ==============================================================================
# 1. ENTRADA DE DADOS DA PLANILHA + PERGUNTAS INTERATIVAS
# ==============================================================================
Show-Banner

Write-Host '  Cole a linha inteira da planilha (copiada do Excel / Google Sheets)' -ForegroundColor White
Write-Host '  e pressione Enter (ou apenas pressione Enter para escolher manualmente):' -ForegroundColor Gray
Write-Host ''
$rawRow = Read-Host '  Linha'

$nome = 'Manual'
$email = 'N/D'
$padrao = 'N/D'
$nbNovo = 'N/D'
$seriePlanilha = ''
$patrimonioNovo = 'N/D'
$webAgentCol = 'N/D'
$doBeyond = $false
$doOffice = $false
$parsedOk = $false

if (-not [string]::IsNullOrWhiteSpace($rawRow)) {
    $cols = $rawRow.Split("`t")
    if ($cols.Count -ge 20) {
        $parsedOk = $true
        $email          = if ($cols.Count -gt 2) { $cols[2].Trim() } else { 'N/D' }
        $nome           = if ($cols.Count -gt 3) { $cols[3].Trim() } else { 'N/D' }
        $padrao         = if ($cols.Count -gt 7) { $cols[7].Trim() } else { 'N/D' }
        $nbNovo         = if ($cols.Count -gt 14) { $cols[14].Trim() } else { 'N/D' }
        $seriePlanilha  = if ($cols.Count -gt 15) { $cols[15].Trim() } else { '' }
        $patrimonioNovo = if ($cols.Count -gt 16) { $cols[16].Trim() } else { 'N/D' }
        $btRaw          = if ($cols.Count -gt 19) { $cols[19].Trim() } else { '' }
        $officeRaw      = if ($cols.Count -gt 20) { $cols[20].Trim() } else { '' }
        $webAgentCol    = if ($cols.Count -gt 21) { $cols[21].Trim() } else { 'N/D' }
        $doBeyond       = Test-ColumnYes $btRaw
        $doOffice       = Test-ColumnYes $officeRaw
    } else {
        Write-Host ''
        Write-Host ('  [AVISO] Foram detectadas apenas ' + $cols.Count + ' colunas separadas por TAB.') -ForegroundColor Yellow
        Write-Host '  Seguindo para selecao manual abaixo.' -ForegroundColor Gray
    }
}

Write-Host ''
if ($parsedOk) {
    Write-Host '  --- Dados lidos da planilha ---' -ForegroundColor Cyan
    Write-Host ('  Nome              : ' + $nome) -ForegroundColor White
    Write-Host ('  E-mail            : ' + $email) -ForegroundColor Gray
    Write-Host ('  Padrao / Modelo   : ' + $padrao + ' / ' + $nbNovo) -ForegroundColor Gray
    Write-Host ('  Patrimonio novo   : ' + $patrimonioNovo) -ForegroundColor Gray
    Write-Host ('  Serie planilha    : ' + $seriePlanilha + '   |   Serie BIOS atual: ' + $serialBios) -ForegroundColor White
    Write-Host ('  BeyondTrust       : ' + ($(if ($doBeyond) { 'SIM (instalar)' } else { 'NAO' }))) -ForegroundColor ($(if ($doBeyond) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }))
    Write-Host ('  Pacote Office     : ' + ($(if ($doOffice) { 'SIM (instalar)' } else { 'NAO' }))) -ForegroundColor ($(if ($doOffice) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }))
    Write-Host ('  WebAgent (info)   : ' + $webAgentCol) -ForegroundColor Gray
    Write-Host ''

    if (-not [string]::IsNullOrWhiteSpace($seriePlanilha) -and $serialBios -ne 'N/D' -and ($seriePlanilha.ToUpperInvariant() -ne $serialBios.ToUpperInvariant())) {
        Write-Host '  [ATENCAO] O numero de serie da planilha NAO bate com o BIOS desta maquina!' -ForegroundColor Yellow
        if (-not (Read-YesNo 'Deseja continuar mesmo assim?' $false)) {
            Write-Host '  Cancelado pelo tecnico.' -ForegroundColor Yellow
            exit 0
        }
        Write-Host ''
    }

    if (-not (Read-YesNo 'Os dados e a selecao de BeyondTrust / Office estao corretos?' $true)) {
        $doBeyond = Read-YesNo 'Instalar BeyondTrust?' $doBeyond
        $doOffice = Read-YesNo 'Instalar Pacote Office 2013?' $doOffice
    }
} else {
    $doBeyond = Read-YesNo 'Instalar BeyondTrust?' $true
    $doOffice = Read-YesNo 'Instalar Pacote Office 2013 Standard (64 bits)?' $true
}

Write-Host ''
Write-Host '  --- Instalacoes extras e configuracoes ---' -ForegroundColor Cyan
$doVisio   = Read-YesNo 'Instalar Visio Standard 2013?' $false
$doProject = Read-YesNo 'Instalar Project Standard 2013?' $false
$doPrinter = Read-YesNo ('Configurar CloudPrinter (' + $PrinterServer + ')?') $doOffice
$doChrome  = Read-YesNo 'Definir Google Chrome como navegador padrao?' $true

$needsWds = ($doBeyond -or $doOffice -or $doVisio -or $doProject)

if ($needsWds) {
    Write-Host ''
    Write-Host '  --- Acesso a rede ---' -ForegroundColor Cyan
    if (-not (Request-NetworkLoginOnce)) {
        Write-Host ''
        Write-Host ('  [ERRO] Nao foi possivel acessar ' + $NetworkRoot + '. Verifique VPN/cabo/credenciais.') -ForegroundColor Red
        [void](Read-Host '  Pressione Enter para sair')
        exit 1
    }
}

# ==============================================================================
# 2. MONTA FILA NA ORDEM MAIS RAPIDA E SEM CONFLITO DE MSI
#    1) Copiar BeyondTrust (robocopy /MT:8) -> rapido
#    2) Instalar BeyondTrust (MSIs leves, ~30s)
#    3) Instalar Office 2013 (setup.exe)
#    4) Instalar Visio 2013 (setup.exe)
#    5) Instalar Project 2013 (setup.exe)
#    6) CloudPrinter (\\10.171.59.83)
#    7) Google Chrome padrao
# ==============================================================================
$steps = New-Object 'System.Collections.Generic.List[string]'
if ($doBeyond)  { $steps.Add('BEYOND_COPY') | Out-Null; $steps.Add('BEYOND_INSTALL') | Out-Null }
if ($doOffice)  { $steps.Add('OFFICE') | Out-Null }
if ($doVisio)   { $steps.Add('VISIO') | Out-Null }
if ($doProject) { $steps.Add('PROJECT') | Out-Null }
if ($doPrinter) { $steps.Add('PRINTER') | Out-Null }
if ($doChrome)  { $steps.Add('CHROME') | Out-Null }

if ($steps.Count -eq 0) {
    Write-Host ''
    Write-Host '  Nenhuma tarefa selecionada. Encerrando.' -ForegroundColor Yellow
    exit 0
}

$totalSteps = $steps.Count
$currentStep = 0
$beyondLocalDir = Join-Path (Join-Path $env:USERPROFILE 'Downloads') 'Agente Beyond 0909'

try {
    foreach ($step in $steps) {
        $currentStep++
        $pct = [int][Math]::Round((($currentStep - 1) / $totalSteps) * 100)

        switch ($step) {
            'BEYOND_COPY' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Copiando BeyondTrust para Downloads')
                if (-not (Test-Path -LiteralPath $BeyondSourceDir)) {
                    Write-InfoLog ('  [ERRO] Pasta nao encontrada: ' + $BeyondSourceDir) Red
                    Add-Result 'BeyondTrust (copia)' 'FALHOU' 'Pasta de rede nao encontrada'
                    continue
                }
                New-Item -ItemType Directory -Path $beyondLocalDir -Force | Out-Null
                Write-InfoLog ('  Origem : ' + $BeyondSourceDir) Gray
                Write-InfoLog ('  Destino: ' + $beyondLocalDir) Gray
                Write-InfoLog '  Copiando com robocopy (/MT:8)...' Cyan
                & robocopy.exe $BeyondSourceDir $beyondLocalDir /E /MT:8 /R:3 /W:2 /NFL /NDL /NJH /NJS /NP | Out-Null
                $rc = $LASTEXITCODE
                if ($rc -lt 8) {
                    Write-InfoLog ('  [OK] Pasta BeyondTrust copiada (robocopy codigo ' + $rc + ').') Green
                    Add-Result 'BeyondTrust (copia)' 'OK' 'Copiado para Downloads'
                } else {
                    Write-InfoLog ('  [ERRO] Falha no robocopy (codigo ' + $rc + ').') Red
                    Add-Result 'BeyondTrust (copia)' 'FALHOU' ('Robocopy codigo ' + $rc)
                }
            }

            'BEYOND_INSTALL' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Instalando BeyondTrust')
                $msi1 = Join-Path $beyondLocalDir 'PrivilegeManagementForWindows_x64.msi'
                $msi2 = Join-Path $beyondLocalDir 'PrivilegeManagementConsoleAdapter_x64.msi'
                if (-not (Test-Path -LiteralPath $msi1) -or -not (Test-Path -LiteralPath $msi2)) {
                    Write-InfoLog '  [ERRO] Instaladores .msi do BeyondTrust nao encontrados em Downloads.' Red
                    Add-Result 'BeyondTrust' 'FALHOU' 'Arquivos .msi ausentes'
                    continue
                }

                $btParams = Get-BeyondTrustParamsFromFile -Folder $beyondLocalDir
                if (-not [string]::IsNullOrWhiteSpace($btParams.FoundFile)) {
                    Write-InfoLog ('  [OK] Parametros lidos de ' + $btParams.FoundFile) Green
                } else {
                    Write-InfoLog '  [AVISO] procedimento.txt nao encontrado ou incompleto. Informe os dados manualmente:' Yellow
                }

                if ([string]::IsNullOrWhiteSpace($btParams.TenantId))       { $btParams.TenantId       = (Read-Host '  TENANTID').Trim() }
                if ([string]::IsNullOrWhiteSpace($btParams.InstallationId)) { $btParams.InstallationId = (Read-Host '  INSTALLATIONID').Trim() }
                if ([string]::IsNullOrWhiteSpace($btParams.InstallationKey)){ $btParams.InstallationKey= (Read-Host '  INSTALLATIONKEY').Trim() }
                if ([string]::IsNullOrWhiteSpace($btParams.ServiceUri))     { $btParams.ServiceUri     = (Read-Host '  SERVICEURI').Trim() }
                if ([string]::IsNullOrWhiteSpace($btParams.GroupId))        { $btParams.GroupId        = (Read-Host '  GROUPID').Trim() }

                $log1 = Join-Path $env:TEMP 'bt_pm_install.log'
                $args1 = '/i "' + $msi1 + '" IC3MODE=' + $btParams.Ic3Mode + ' /qn /norestart /L*v "' + $log1 + '"'
                $r1 = Invoke-InstallerWithRetry -Label 'BeyondTrust PM' -FilePath 'msiexec.exe' -ArgumentList $args1 -WorkingDirectory $beyondLocalDir

                if ($r1 -eq 'OK' -or $r1 -eq 'REBOOT') {
                    $log2 = Join-Path $env:TEMP 'bt_adapter_install.log'
                    $args2 = '/i "' + $msi2 + '" TENANTID="' + $btParams.TenantId + '" INSTALLATIONID="' + $btParams.InstallationId + '" INSTALLATIONKEY="' + $btParams.InstallationKey + '" SERVICEURI="' + $btParams.ServiceUri + '" GROUPID="' + $btParams.GroupId + '" /qn /norestart /L*v "' + $log2 + '"'
                    $r2 = Invoke-InstallerWithRetry -Label 'BeyondTrust Adapter' -FilePath 'msiexec.exe' -ArgumentList $args2 -WorkingDirectory $beyondLocalDir
                    Add-Result 'BeyondTrust' $r2 ('PM: ' + $r1 + ' | Adapter: ' + $r2)
                } else {
                    Add-Result 'BeyondTrust' $r1 ('Falha no PrivilegeManagementForWindows (' + $r1 + ')')
                }
            }

            'OFFICE' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Instalando Office 2013 Standard')
                if (-not (Test-Path -LiteralPath $OfficeSetupExe)) {
                    Write-InfoLog ('  [ERRO] setup.exe nao encontrado: ' + $OfficeSetupExe) Red
                    Add-Result 'Office 2013 Standard' 'FALHOU' 'setup.exe nao encontrado'
                    continue
                }
                $officeDir = Split-Path -Parent $OfficeSetupExe
                $res = Invoke-InstallerWithRetry -Label 'Office 2013' -FilePath $OfficeSetupExe -ArgumentList '' -WorkingDirectory $officeDir
                Add-Result 'Office 2013 Standard' $res $res
            }

            'VISIO' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Instalando Visio Standard 2013')
                if (-not (Test-Path -LiteralPath $VisioSetupExe)) {
                    Write-InfoLog ('  [ERRO] setup.exe nao encontrado: ' + $VisioSetupExe) Red
                    Add-Result 'Visio Standard 2013' 'FALHOU' 'setup.exe nao encontrado'
                    continue
                }
                $visioDir = Split-Path -Parent $VisioSetupExe
                $res = Invoke-InstallerWithRetry -Label 'Visio 2013' -FilePath $VisioSetupExe -ArgumentList '' -WorkingDirectory $visioDir
                Add-Result 'Visio Standard 2013' $res $res
            }

            'PROJECT' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Instalando Project Standard 2013')
                if (-not (Test-Path -LiteralPath $ProjectSetupExe)) {
                    Write-InfoLog ('  [ERRO] setup.exe nao encontrado: ' + $ProjectSetupExe) Red
                    Add-Result 'Project Standard 2013' 'FALHOU' 'setup.exe nao encontrado'
                    continue
                }
                $projectDir = Split-Path -Parent $ProjectSetupExe
                $res = Invoke-InstallerWithRetry -Label 'Project 2013' -FilePath $ProjectSetupExe -ArgumentList '' -WorkingDirectory $projectDir
                Add-Result 'Project Standard 2013' $res $res
            }

            'PRINTER' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Configurando CloudPrinter')
                if (-not (Test-Path -LiteralPath $PrinterServer)) {
                    [void](Connect-ShareWithSavedCreds -ShareRoot $PrinterServer -CheckPath $PrinterServer)
                }
                $printerTarget = $null
                try {
                    $candidates = @(Get-ChildItem -LiteralPath $PrinterServer -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '(?i)CloudPrinter' })
                    if ($candidates.Count -gt 0) {
                        $printerTarget = $candidates[0]
                    }
                } catch {}

                if ($null -ne $printerTarget -and ($printerTarget.Extension -match '(?i)\.(exe|bat|cmd|msi|lnk)$')) {
                    Write-InfoLog ('  [OK] Encontrado: ' + $printerTarget.FullName) Green
                    try {
                        Start-Process -FilePath $printerTarget.FullName
                        Add-Result 'CloudPrinter' 'OK' ('Executado: ' + $printerTarget.Name)
                    } catch {
                        Start-Process -FilePath 'explorer.exe' -ArgumentList $PrinterServer
                        Add-Result 'CloudPrinter' 'AVISO' 'Pasta aberta no Explorer'
                    }
                } else {
                    Write-InfoLog ('  [INFO] Abrindo ' + $PrinterServer + ' no Explorer para conectar CloudPrinter.') Yellow
                    Start-Process -FilePath 'explorer.exe' -ArgumentList $PrinterServer
                    Add-Result 'CloudPrinter' 'AVISO' ('Aberto ' + $PrinterServer + ' para execucao')
                }
                Start-Sleep -Seconds 2
            }

            'CHROME' {
                Show-Banner -Percent $pct -StepLabel ('Etapa ' + $currentStep + '/' + $totalSteps + ': Configurando Google Chrome padrao')
                $chromeExe = Find-ChromeExe
                if ($null -eq $chromeExe) {
                    Write-InfoLog '  [AVISO] Google Chrome nao encontrado nesta maquina.' Yellow
                    Add-Result 'Google Chrome padrao' 'AVISO' 'Chrome nao instalado'
                    continue
                }
                try {
                    Start-Process -FilePath $chromeExe -ArgumentList '--make-default-browser'
                } catch {}
                try {
                    Start-Process -FilePath 'ms-settings:defaultapps?registeredAppMachine=Google%20Chrome'
                } catch {
                    try { Start-Process -FilePath 'ms-settings:defaultapps' } catch {}
                }
                Write-InfoLog '  [INFO] Tela de Apps Padrao aberta. No Windows 11 clique em "Definir padrao" no Chrome.' Cyan
                Add-Result 'Google Chrome padrao' 'OK' 'Configuracoes abertas para confirmacao'
                Start-Sleep -Seconds 2
            }
        }
    }
} finally {
    # Limpa credenciais e compartilhamentos montados pelo script
    foreach ($sh in $script:MountedShares) {
        & net.exe use $sh /delete /y >$null 2>&1
    }
    $script:NetSecurePass = $null
    $script:NetUser = $null
}

# SALVA LOG EM %TEMP% (sem senhas nem chaves)
$stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
$logFile = Join-Path $env:TEMP ('Refresh_Config_' + $hostname + '_' + $stamp + '.log')
try {
    [IO.File]::WriteAllLines($logFile, $script:LogLines.ToArray(), [Text.UTF8Encoding]::new($true))
} catch {}

# RESUMO FINAL (100%)
Show-Banner -Percent 100 -StepLabel 'Concluido!'
Write-Host '  Resumo final:' -ForegroundColor White
Write-Host ''
foreach ($res in $script:Results) {
    $c = [ConsoleColor]::Gray
    if ($res.Status -eq 'OK' -or $res.Status -eq 'REBOOT') { $c = [ConsoleColor]::Green }
    elseif ($res.Status -eq 'AVISO' -or $res.Status -eq 'CANCELADO') { $c = [ConsoleColor]::Yellow }
    else { $c = [ConsoleColor]::Red }
    Write-Host ('    [' + $res.Status.PadRight(9) + '] ') -NoNewline -ForegroundColor $c
    Write-Host ($res.Task.PadRight(24) + ' - ' + $res.Detail) -ForegroundColor White
}
Write-Host ''
Write-Host ('  Log salvo em: ' + $logFile) -ForegroundColor DarkGray
Write-Host ''
Write-Host '------------------------------------------------------------------------' -ForegroundColor DarkGray

if ($script:NeedsReboot) {
    Write-Host '  Alguns instaladores solicitaram reinicializacao para concluir.' -ForegroundColor Yellow
}

if (Read-YesNo 'Deseja reiniciar o computador agora para aplicar as atualizacoes?' $true) {
    Write-Host '  Reiniciando em 15 segundos... (para cancelar, rode: shutdown /a)' -ForegroundColor Yellow
    & shutdown.exe /r /t 15 /c 'Reiniciando para aplicar configuracoes do Refresh TOTVS.'
} else {
    Write-Host '  Lembre-se de reiniciar o computador antes de entregar ao colaborador.' -ForegroundColor Gray
    [void](Read-Host '  Pressione Enter para sair')
}

exit 0
