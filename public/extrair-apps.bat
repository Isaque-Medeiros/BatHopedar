@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
title BatHopedar - Extrair Todos os Programas e Startup

set "BAT_SELF=%~f0"
set "TMP_PS1=%TEMP%\extrair_apps_%RANDOM%_%RANDOM%.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:BAT_SELF,[Text.UTF8Encoding]::new($false)); $m='::' + ' __PS1_EXTRACTOR_START__'; $i=$c.LastIndexOf($m); if($i -lt 0){Write-Error 'Marcador interno nao encontrado.'; exit 1}; $s=$c.Substring($i+$m.Length); [IO.File]::WriteAllText($env:TMP_PS1,$s,[Text.UTF8Encoding]::new($true))"

if errorlevel 1 (
    echo.
    echo [ERRO] Nao foi possivel preparar o coletor neste computador.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TMP_PS1%"
set "EXIT_CODE=%ERRORLEVEL%"

if exist "%TMP_PS1%" del /q "%TMP_PS1%" >nul 2>&1

echo.
pause
exit /b %EXIT_CODE%

:: __PS1_EXTRACTOR_START__
# ==============================================================================
# BatHopedar - Extrator Completo de Inventario (Cloud vs Normal)
# Compativel com Windows PowerShell 5.1 | Somente leitura | Salva .txt no Desktop
# ==============================================================================

$ErrorActionPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {}

$lines = New-Object 'System.Collections.Generic.List[string]'

function Add-Line {
    param([string]$Text = '')
    $lines.Add($Text) | Out-Null
}

function Add-Section {
    param([string]$Title)
    Add-Line ''
    Add-Line '========================================================================'
    Add-Line ('  ' + $Title)
    Add-Line '========================================================================'
}

function Add-KV {
    param([string]$Label, [string]$Value)
    Add-Line ('  ' + $Label.PadRight(26) + ': ' + $Value)
}

function Format-DateBR {
    param([object]$DateObj)
    if ($null -eq $DateObj) { return 'N/D' }
    try {
        return ([DateTime]$DateObj).ToString('dd/MM/yyyy HH:mm:ss')
    } catch {
        return 'N/D'
    }
}

function Convert-UnixSeconds {
    param([object]$Unix)
    if ($null -eq $Unix) { return $null }
    try {
        $u = [int64]$Unix
        if ($u -le 0) { return $null }
        return [DateTimeOffset]::FromUnixTimeSeconds($u).LocalDateTime
    } catch {
        return $null
    }
}

function Get-StartupApprovedMap {
    param([string]$RegistryPath)
    $map = @{}
    if (-not (Test-Path $RegistryPath)) { return $map }
    $props = Get-ItemProperty -Path $RegistryPath -ErrorAction SilentlyContinue
    if ($null -eq $props) { return $map }
    $skip = @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')
    foreach ($p in $props.PSObject.Properties) {
        if ($skip -contains $p.Name) { continue }
        $bytes = $p.Value
        if ($bytes -is [byte[]] -and $bytes.Length -ge 1) {
            $first = [int]$bytes[0]
            if (($first -band 1) -eq 1) {
                $map[$p.Name.ToLowerInvariant()] = 'DESATIVADO'
            } else {
                $map[$p.Name.ToLowerInvariant()] = 'ATIVO'
            }
        }
    }
    return $map
}

try { Clear-Host } catch {}
Write-Host '========================================================================' -ForegroundColor Cyan
Write-Host '   BATHOPEDAR - COLETOR COMPLETO DE PROGRAMAS E STARTUP' -ForegroundColor Cyan
Write-Host '========================================================================' -ForegroundColor Cyan
Write-Host '  Coletando dados do sistema, Win32, AppX, Startup e servicos...' -ForegroundColor DarkGray

# 1. IDENTIFICACAO DA MAQUINA E SISTEMA
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$hostname = $env:COMPUTERNAME
$serial = 'N/D'
$manufacturer = 'N/D'
$model = 'N/D'
$osCaption = ''

$bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
if ($null -ne $bios -and -not [string]::IsNullOrWhiteSpace($bios.SerialNumber)) {
    $serial = $bios.SerialNumber.Trim()
} else {
    $csp = Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction SilentlyContinue
    if ($null -ne $csp -and -not [string]::IsNullOrWhiteSpace($csp.IdentifyingNumber)) {
        $serial = $csp.IdentifyingNumber.Trim()
    }
}

$cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
if ($null -ne $cs) {
    if (-not [string]::IsNullOrWhiteSpace($cs.Manufacturer)) { $manufacturer = $cs.Manufacturer.Trim() }
    if (-not [string]::IsNullOrWhiteSpace($cs.Model)) { $model = $cs.Model.Trim() }
}

$wmiOs = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
if ($null -ne $wmiOs) { $osCaption = [string]$wmiOs.Caption }

$cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
$productNameRaw = if ($cv) { [string]$cv.ProductName } else { '' }
$displayVersion = if ($cv -and $cv.DisplayVersion) { ([string]$cv.DisplayVersion).Trim() } else { 'N/D' }
$editionId = if ($cv -and $cv.EditionID) { ([string]$cv.EditionID).Trim() } else { 'N/D' }
$currentBuildStr = if ($cv -and $cv.CurrentBuild) { ([string]$cv.CurrentBuild).Trim() } else { '0' }
$currentBuildNum = 0
[int]::TryParse($currentBuildStr, [ref]$currentBuildNum) | Out-Null
$ubr = if ($cv -and $null -ne $cv.UBR) { [string]$cv.UBR } else { '0' }
$buildLabEx = if ($cv -and $cv.BuildLabEx) { ([string]$cv.BuildLabEx).Trim() } else { 'N/D' }
$osInstallDate = if ($cv -and $cv.InstallDate) { Convert-UnixSeconds $cv.InstallDate } else { $null }

$osPretty = $productNameRaw
if ($currentBuildNum -ge 22000 -and $osPretty -match 'Windows 10') {
    $osPretty = $osPretty -replace 'Windows 10', 'Windows 11'
}
if (-not [string]::IsNullOrWhiteSpace($osCaption) -and $osCaption -match 'Windows 11') {
    $osPretty = ($osCaption -replace '^Microsoft\s+', '').Trim()
}

$wuPolicyInfo = 'Nao definida'
$wuPolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
if (Test-Path $wuPolicyPath) {
    $pol = Get-ItemProperty -Path $wuPolicyPath -ErrorAction SilentlyContinue
    if ($null -ne $pol -and $pol.TargetReleaseVersionInfo) {
        $activeText = if ($pol.TargetReleaseVersion -eq 1) { ' (ativa)' } else { ' (inativa)' }
        $wuPolicyInfo = ([string]$pol.TargetReleaseVersionInfo).Trim() + $activeText
    }
}

$sourceOsSummary = 'Nenhum'
$sourceKeys = @(Get-ChildItem -Path 'HKLM:\SYSTEM\Setup' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Source OS*' })
if ($sourceKeys.Count -gt 0) {
    $sParts = New-Object 'System.Collections.Generic.List[string]'
    foreach ($sk in $sourceKeys) {
        $sp = Get-ItemProperty -Path $sk.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $sp) { continue }
        $sv = if ($sp.DisplayVersion) { ([string]$sp.DisplayVersion).Trim() } elseif ($sp.ReleaseId) { ([string]$sp.ReleaseId).Trim() } else { 'N/D' }
        $sb = if ($sp.CurrentBuild) { ([string]$sp.CurrentBuild).Trim() } elseif ($sp.CurrentBuildNumber) { ([string]$sp.CurrentBuildNumber).Trim() } else { 'N/D' }
        $sd = Format-DateBR (Convert-UnixSeconds $sp.InstallDate)
        $sParts.Add($sv + ' (build ' + $sb + ', ' + $sd + ')') | Out-Null
    }
    if ($sParts.Count -gt 0) { $sourceOsSummary = ($sParts -join ' | ') }
}

$hasWinOld = if (Test-Path -LiteralPath 'C:\Windows.old') { 'SIM' } else { 'NAO' }

# 2. TODOS OS PROGRAMAS WIN32 (INCLUINDO COMPONENTES OCULTOS COM DISPLAYNAME)
$win32Map = @{}
$uninstallRoots = @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x64' },
    @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x86' },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-User' }
)

foreach ($ur in $uninstallRoots) {
    $items = @(Get-ItemProperty -Path $ur.Path -ErrorAction SilentlyContinue)
    foreach ($it in $items) {
        $name = [string]$it.DisplayName
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        $name = $name.Trim()
        if ($it.ReleaseType -match '^(Update|Hotfix|Security Update)$') { continue }
        if ($name -match '^(Update for|Security Update for|Hotfix for|KB\d{6,})') { continue }
        $ver = if ($it.DisplayVersion) { ([string]$it.DisplayVersion).Trim() } else { '-' }
        $pub = if ($it.Publisher) { ([string]$it.Publisher).Trim() } else { '-' }
        $isHidden = ($it.SystemComponent -eq 1 -or -not [string]::IsNullOrWhiteSpace([string]$it.ParentKeyName))
        $tag = if ($isHidden) { $ur.Source + ',oculto' } else { $ur.Source }
        $key = ($name.ToLowerInvariant() + '|' + $ver.ToLowerInvariant() + '|' + $ur.Source)
        if (-not $win32Map.ContainsKey($key)) {
            $win32Map[$key] = [PSCustomObject]@{
                Name      = $name
                Version   = $ver
                Publisher = $pub
                Source    = $tag
            }
        }
    }
}
$win32Apps = @($win32Map.Values | Sort-Object -Property Name, Source)

# 3. TODOS OS PACOTES APPX / MICROSOFT STORE (NAO-FRAMEWORK / NAO-SYSTEM)
$appxList = New-Object 'System.Collections.Generic.List[object]'
try {
    $appxItems = @(Get-AppxPackage -ErrorAction SilentlyContinue)
    foreach ($ax in $appxItems) {
        if ($ax.IsFramework) { continue }
        if ([string]$ax.SignatureKind -eq 'System') { continue }
        $axName = [string]$ax.Name
        if ([string]::IsNullOrWhiteSpace($axName)) { continue }
        $appxList.Add([PSCustomObject]@{
            Name    = $axName
            Version = [string]$ax.Version
            Pub     = [string]$ax.Publisher
        }) | Out-Null
    }
} catch {}
$appxApps = @($appxList | Sort-Object -Property Name -Unique)

# 4. TODOS OS APLICATIVOS DE INICIALIZACAO (STARTUP)
$approvedHklmRun    = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$approvedHklmRun32  = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'
$approvedHklmFolder = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
$approvedHkcuRun    = Get-StartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$approvedHkcuFolder = Get-StartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'

$startupItems = New-Object 'System.Collections.Generic.List[object]'
$skipProps = @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')

$runLocations = @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKLM Run'; Map = $approvedHklmRun },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'HKLM RunOnce'; Map = @{} },
    @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKLM Run32'; Map = $approvedHklmRun32 },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKCU Run'; Map = $approvedHkcuRun },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'HKCU RunOnce'; Map = @{} }
)

foreach ($loc in $runLocations) {
    if (-not (Test-Path $loc.Path)) { continue }
    $props = Get-ItemProperty -Path $loc.Path -ErrorAction SilentlyContinue
    if ($null -eq $props) { continue }
    foreach ($p in $props.PSObject.Properties) {
        if ($skipProps -contains $p.Name) { continue }
        $cmd = ([string]$p.Value).Trim()
        $lookup = $p.Name.ToLowerInvariant()
        $status = if ($loc.Map.ContainsKey($lookup)) { $loc.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{
            Name    = $p.Name
            Status  = $status
            Scope   = $loc.Scope
            Command = $cmd
        }) | Out-Null
    }
}

$startupFolders = @(
    @{ Path = [Environment]::GetFolderPath('Startup'); Scope = 'Pasta Usuario'; Map = $approvedHkcuFolder },
    @{ Path = [Environment]::GetFolderPath('CommonStartup'); Scope = 'Pasta Todos'; Map = $approvedHklmFolder }
)
foreach ($sf in $startupFolders) {
    if ([string]::IsNullOrWhiteSpace($sf.Path) -or -not (Test-Path $sf.Path)) { continue }
    $files = @(Get-ChildItem -LiteralPath $sf.Path -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })
    foreach ($f in $files) {
        $lookup = $f.Name.ToLowerInvariant()
        $status = if ($sf.Map.ContainsKey($lookup)) { $sf.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{
            Name    = $f.Name
            Status  = $status
            Scope   = $sf.Scope
            Command = $f.FullName
        }) | Out-Null
    }
}
$startupItems = @($startupItems | Sort-Object -Property Scope, Name)

# 5. SERVICOS DE TERCEIROS (FORA DE SYSTEM32 / SVCHOST)
$servicesList = New-Object 'System.Collections.Generic.List[object]'
try {
    $allSvcs = @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue)
    foreach ($sv in $allSvcs) {
        $pn = [string]$sv.PathName
        if ([string]::IsNullOrWhiteSpace($pn)) { continue }
        if ($pn -match '(?i)\\Windows\\system32\\|\\Windows\\SysWOW64\\|\\Windows\\servicing\\') { continue }
        $servicesList.Add([PSCustomObject]@{
            Name        = [string]$sv.Name
            DisplayName = [string]$sv.DisplayName
            State       = [string]$sv.State
            StartMode   = [string]$sv.StartMode
            PathName    = $pn.Trim()
        }) | Out-Null
    }
} catch {}
$thirdPartyServices = @($servicesList | Sort-Object -Property DisplayName)

# MONTAGEM DO RELATORIO LIMPO
Add-Line '========================================================================'
Add-Line '   BATHOPEDAR - INVENTARIO COMPLETO PARA COMPARACAO (CLOUD vs NORMAL)'
Add-Line '========================================================================'

Add-Section '1. IDENTIFICACAO DA MAQUINA E SISTEMA'
Add-KV 'Data da coleta' (Format-DateBR (Get-Date))
Add-KV 'Hostname' $hostname
Add-KV 'Numero de serie (BIOS)' $serial
Add-KV 'Fabricante / Modelo' ($manufacturer + ' / ' + $model)
Add-KV 'Executando como Admin' ($(if ($isAdmin) { 'Sim' } else { 'Nao' }))
Add-KV 'Sistema operacional' $osPretty
Add-KV 'Edicao' $editionId
Add-KV 'Versao (DisplayVersion)' $displayVersion
Add-KV 'Build completa' ($currentBuildStr + '.' + $ubr)
Add-KV 'BuildLabEx' $buildLabEx
Add-KV 'Data de instalacao SO' (Format-DateBR $osInstallDate)
Add-KV 'Politica versao alvo' $wuPolicyInfo
Add-KV 'Source OS anterior' $sourceOsSummary
Add-KV 'Pasta C:\Windows.old' $hasWinOld

Add-Section ('2. PROGRAMAS INSTALADOS - WIN32 (' + $win32Apps.Count + ' itens)')
if ($win32Apps.Count -eq 0) {
    Add-Line '  Nenhum programa Win32 encontrado.'
} else {
    foreach ($app in $win32Apps) {
        Add-Line ('  - ' + $app.Name + '  |  v' + $app.Version + '  |  ' + $app.Source + '  |  ' + $app.Publisher)
    }
}

Add-Section ('3. APLICATIVOS MICROSOFT STORE / APPX (' + $appxApps.Count + ' itens)')
if ($appxApps.Count -eq 0) {
    Add-Line '  Nenhum pacote AppX encontrado.'
} else {
    foreach ($ax in $appxApps) {
        Add-Line ('  - ' + $ax.Name + '  |  v' + $ax.Version + '  |  AppX')
    }
}

Add-Section ('4. APLICATIVOS DE INICIALIZACAO (' + $startupItems.Count + ' itens)')
if ($startupItems.Count -eq 0) {
    Add-Line '  Nenhum item de inicializacao encontrado.'
} else {
    foreach ($si in $startupItems) {
        Add-Line ('  [' + $si.Status.PadRight(10) + '] ' + $si.Scope.PadRight(13) + ' | ' + $si.Name)
        if (-not [string]::IsNullOrWhiteSpace($si.Command)) {
            $cmdShort = if ($si.Command.Length -gt 140) { $si.Command.Substring(0, 140) + '...' } else { $si.Command }
            Add-Line ('                 -> ' + $cmdShort)
        }
    }
}

Add-Section ('5. SERVICOS DE TERCEIROS (' + $thirdPartyServices.Count + ' itens)')
if ($thirdPartyServices.Count -eq 0) {
    Add-Line '  Nenhum servico de terceiros encontrado.'
} else {
    foreach ($sv in $thirdPartyServices) {
        Add-Line ('  [' + $sv.State.PadRight(7) + ' / ' + $sv.StartMode.PadRight(8) + '] ' + $sv.DisplayName + ' (' + $sv.Name + ')')
        $pathShort = if ($sv.PathName.Length -gt 140) { $sv.PathName.Substring(0, 140) + '...' } else { $sv.PathName }
        Add-Line ('                 -> ' + $pathShort)
    }
}

Add-Line ''
Add-Line '========================================================================'
Add-Line '  FIM DO INVENTARIO - BatHopedar'
Add-Line '========================================================================'

# SALVA AUTOMATICAMENTE NO DESKTOP
$desktop = [Environment]::GetFolderPath('Desktop')
if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) {
    $desktop = Join-Path $env:USERPROFILE 'Desktop'
}
if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) {
    $desktop = $env:TEMP
}

$safeHost = ($hostname -replace '[^a-zA-Z0-9_-]', '_')
$safeVer = ($displayVersion -replace '[^a-zA-Z0-9_-]', '_')
$stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
$fileName = 'Inventario_' + $safeHost + '_' + $safeVer + '_' + $stamp + '.txt'
$outPath = Join-Path $desktop $fileName

try {
    [IO.File]::WriteAllLines($outPath, $lines.ToArray(), [Text.UTF8Encoding]::new($true))
    Write-Host ''
    Write-Host '  [OK] Inventario concluido e salvo com sucesso!' -ForegroundColor Green
    Write-Host ('  Arquivo : ' + $outPath) -ForegroundColor White
    Write-Host ''
    Write-Host ('  Resumo coletado:') -ForegroundColor Cyan
    Write-Host ('    - Sistema        : ' + $osPretty + ' ' + $displayVersion + ' (build ' + $currentBuildStr + '.' + $ubr + ')') -ForegroundColor Gray
    Write-Host ('    - Programas Win32: ' + $win32Apps.Count) -ForegroundColor Gray
    Write-Host ('    - Pacotes AppX   : ' + $appxApps.Count) -ForegroundColor Gray
    Write-Host ('    - Startup        : ' + $startupItems.Count) -ForegroundColor Gray
    Write-Host ('    - Servicos 3rd   : ' + $thirdPartyServices.Count) -ForegroundColor Gray
    Write-Host ''
    $openAns = Read-Host '  Deseja abrir o arquivo .txt agora no Bloco de Notas? [S/N]'
    if ($openAns -match '^(s|sim|y|yes)$') {
        Start-Process notepad.exe -ArgumentList ('"' + $outPath + '"')
    }
} catch {
    Write-Host ''
    Write-Host '  [ERRO] Nao foi possivel salvar o arquivo automaticamente.' -ForegroundColor Red
}

exit 0
