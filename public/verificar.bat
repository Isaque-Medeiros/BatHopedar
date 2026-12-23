@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
title BatHopedar - Verificador Cloud (25H2) vs Normal (26H2)

set "BAT_SELF=%~f0"
set "TMP_PS1=%TEMP%\verificador_bathopedar_%RANDOM%_%RANDOM%.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:BAT_SELF,[Text.UTF8Encoding]::new($false)); $m='::' + ' __PS1_PAYLOAD_START__'; $i=$c.LastIndexOf($m); if($i -lt 0){Write-Error 'Marcador interno nao encontrado.'; exit 1}; $s=$c.Substring($i+$m.Length); [IO.File]::WriteAllText($env:TMP_PS1,$s,[Text.UTF8Encoding]::new($true))"

if errorlevel 1 (
    echo.
    echo [ERRO] Nao foi possivel preparar o verificador neste computador.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TMP_PS1%"
set "EXIT_CODE=%ERRORLEVEL%"

if exist "%TMP_PS1%" del /q "%TMP_PS1%" >nul 2>&1

exit /b %EXIT_CODE%

:: __PS1_PAYLOAD_START__
# ==============================================================================
# BatHopedar - Verificador de Maquina Windows (Cloud 25H2 vs Normal 26H2)
# Customizado com base no inventario real TOTVS (Cloud vs Normal)
# Compativel com Windows PowerShell 5.1 | Somente leitura | Sem alteracoes no SO
# ==============================================================================

# === CONFIG_APPS_START ===
# Diferencas reais mapeadas a partir dos relatorios Cloud e Normal enviados:
$AppsExclusivosCloud = @(
    'Yubico Authenticator',
    'YubiKey Manager CLI',
    'Oracle VirtualBox Guest Additions'
)
$AppsExclusivosNormal = @(
    # Nenhum app Win32 exclusivo identificado na maquina Normal comparada
)
$StartupExclusivoCloud = @(
    'VBoxTray'
)
$StartupExclusivoNormal = @(
    # Nenhum item de startup exclusivo identificado na maquina Normal comparada
)
# === CONFIG_APPS_END ===

$ErrorActionPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {}

$script:ReportLines = New-Object 'System.Collections.Generic.List[string]'

function Add-ReportLine {
    param([string]$Text = '')
    $script:ReportLines.Add($Text) | Out-Null
}

function Add-ReportSection {
    param([string]$Title)
    Add-ReportLine ''
    Add-ReportLine '========================================================================'
    Add-ReportLine ('  ' + $Title)
    Add-ReportLine '========================================================================'
}

function Add-ReportKV {
    param([string]$Label, [string]$Value)
    Add-ReportLine ('  ' + $Label.PadRight(26) + ': ' + $Value)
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

function Convert-FileTimeDwords {
    param([object]$High, [object]$Low)
    if ($null -eq $High -or $null -eq $Low) { return $null }
    try {
        $h = ([int64]$High) -band 0xFFFFFFFFL
        $l = ([int64]$Low) -band 0xFFFFFFFFL
        $ft = ($h -shl 32) -bor $l
        if ($ft -le 0) { return $null }
        return [DateTime]::FromFileTimeUtc($ft).ToLocalTime()
    } catch {
        return $null
    }
}

function Get-CbsStateLabel {
    param([object]$State)
    if ($null -eq $State) { return 'Desconhecido' }
    switch ([int]$State) {
        0   { return 'Ausente (0)' }
        16  { return 'Detectado (16)' }
        32  { return 'Desinstalado (32)' }
        48  { return 'Resolvido parcial (48)' }
        64  { return 'Preparado/Staged (64)' }
        80  { return 'Resolvido (80)' }
        96  { return 'Install Pending (96)' }
        112 { return 'Instalado (112)' }
        128 { return 'Substituido/Superseded (128)' }
        default { return ('Codigo ' + $State) }
    }
}

function Get-WuResultLabel {
    param([int]$Code)
    switch ($Code) {
        0 { return 'Nao iniciado' }
        1 { return 'Em andamento' }
        2 { return 'Sucesso' }
        3 { return 'Sucesso com erros' }
        4 { return 'Falha' }
        5 { return 'Abortado' }
        default { return ('Codigo ' + $Code) }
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

function Get-NormalizedVersionText {
    param([string]$ProductName, [int]$BuildNumber, [string]$OsCaption)
    $base = $ProductName
    if ([string]::IsNullOrWhiteSpace($base)) { $base = $OsCaption }
    if ($BuildNumber -ge 22000 -and $base -match 'Windows 10') {
        $base = $base -replace 'Windows 10', 'Windows 11'
    }
    if (-not [string]::IsNullOrWhiteSpace($OsCaption) -and $OsCaption -match 'Windows 11') {
        return ($OsCaption -replace '^Microsoft\s+', '').Trim()
    }
    return $base.Trim()
}

function Write-FlagLine {
    param(
        [string]$Label,
        [bool]$Found,
        [string]$Detail,
        [ConsoleColor]$FoundColor = [ConsoleColor]::Cyan
    )
    if ($Found) {
        Write-Host '    [SIM] ' -NoNewline -ForegroundColor $FoundColor
        Write-Host ($Label.PadRight(36) + ' ' + $Detail) -ForegroundColor White
    } else {
        Write-Host '    [NAO] ' -NoNewline -ForegroundColor DarkGray
        Write-Host ($Label.PadRight(36) + ' ' + $Detail) -ForegroundColor DarkGray
    }
}

try { Clear-Host } catch {}
Write-Host ''
Write-Host '  BatHopedar - Analisando maquina (Cloud 25H2 vs Normal 26H2)...' -ForegroundColor Cyan
Write-Host '  Aguarde alguns segundos...' -ForegroundColor DarkGray

# 1. IDENTIDADE E PRIVILEGIOS
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$hostname = $env:COMPUTERNAME
$userName = $env:USERNAME
$serial = 'N/D'
$manufacturer = 'N/D'
$model = 'N/D'
$osCaption = ''
$joinStatus = 'N/D'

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

try {
    $dsreg = & dsregcmd.exe /status 2>$null
    if ($null -ne $dsreg) {
        $aad = ($dsreg | Select-String -Pattern 'AzureAdJoined\s*:\s*(\w+)' | Select-Object -First 1)
        $dom = ($dsreg | Select-String -Pattern 'DomainJoined\s*:\s*(\w+)' | Select-Object -First 1)
        $aadVal = if ($aad) { $aad.Matches[0].Groups[1].Value } else { 'NO' }
        $domVal = if ($dom) { $dom.Matches[0].Groups[1].Value } else { 'NO' }
        if ($aadVal -eq 'YES' -and $domVal -eq 'YES') { $joinStatus = 'Hibrido (AD + Entra ID)' }
        elseif ($aadVal -eq 'YES') { $joinStatus = 'Entra ID (Azure AD)' }
        elseif ($domVal -eq 'YES') { $joinStatus = 'Dominio Local (AD)' }
        else { $joinStatus = 'Workgroup' }
    }
} catch {}

# 2. VERSAO ATUAL DO WINDOWS
$cvPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$cv = Get-ItemProperty -Path $cvPath -ErrorAction SilentlyContinue

$productNameRaw = if ($cv) { [string]$cv.ProductName } else { '' }
$displayVersion = if ($cv -and $cv.DisplayVersion) { ([string]$cv.DisplayVersion).Trim() } else { 'N/D' }
$editionId      = if ($cv -and $cv.EditionID) { ([string]$cv.EditionID).Trim() } else { 'N/D' }
$currentBuildStr = if ($cv -and $cv.CurrentBuild) { ([string]$cv.CurrentBuild).Trim() } else { '0' }
$currentBuildNum = 0
[int]::TryParse($currentBuildStr, [ref]$currentBuildNum) | Out-Null
$ubr = if ($cv -and $null -ne $cv.UBR) { [string]$cv.UBR } else { '0' }
$buildLabEx = if ($cv -and $cv.BuildLabEx) { ([string]$cv.BuildLabEx).Trim() } else { 'N/D' }
$osInstallDate = if ($cv -and $cv.InstallDate) { Convert-UnixSeconds $cv.InstallDate } else { $null }
$osPrettyName = Get-NormalizedVersionText -ProductName $productNameRaw -BuildNumber $currentBuildNum -OsCaption $osCaption
$fullBuild = $currentBuildStr + '.' + $ubr

# 3. SINAL FORENSE A: SOURCE OS
$sourceOsList = New-Object 'System.Collections.Generic.List[object]'
$sourceKeys = @(Get-ChildItem -Path 'HKLM:\SYSTEM\Setup' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Source OS*' })
foreach ($sk in $sourceKeys) {
    $sp = Get-ItemProperty -Path $sk.PSPath -ErrorAction SilentlyContinue
    if ($null -eq $sp) { continue }
    $sDisplay = if ($sp.DisplayVersion) { ([string]$sp.DisplayVersion).Trim() } elseif ($sp.ReleaseId) { ([string]$sp.ReleaseId).Trim() } else { 'N/D' }
    $sBuild = if ($sp.CurrentBuild) { ([string]$sp.CurrentBuild).Trim() } elseif ($sp.CurrentBuildNumber) { ([string]$sp.CurrentBuildNumber).Trim() } else { 'N/D' }
    $sUbr = if ($null -ne $sp.UBR) { [string]$sp.UBR } else { '0' }
    $sDate = if ($sp.InstallDate) { Convert-UnixSeconds $sp.InstallDate } else { $null }
    $updateLabel = ''
    if ($sk.PSChildName -match '\((.+)\)') { $updateLabel = $Matches[1] }
    $sourceOsList.Add([PSCustomObject]@{
        KeyName        = $sk.PSChildName
        UpdatedText    = $updateLabel
        DisplayVersion = $sDisplay
        Build          = ($sBuild + '.' + $sUbr)
        InstallDate    = $sDate
    }) | Out-Null
}
$sourceOsList = @($sourceOsList | Sort-Object -Property InstallDate -Descending)

# 4. SINAL FORENSE B: PACOTES CBS / ENABLEMENT PACKAGES (eKB)
$cbsPackages = New-Object 'System.Collections.Generic.List[object]'
try {
    $pkgRoot = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Packages')
    if ($null -ne $pkgRoot) {
        $pattern = '(?i)(Enablement[-_]Package|(24H2|25H2|26H2)Enablement|Ge2[456]H2.*Enablement|KB5043080|KB5054156|KB5065789|KB5071417|KB5072033|KB5074109)'
        $names = $pkgRoot.GetSubKeyNames()
        foreach ($n in $names) {
            if ($n -match $pattern) {
                $sub = $pkgRoot.OpenSubKey($n)
                if ($null -eq $sub) { continue }
                try {
                    $st = $sub.GetValue('CurrentState')
                    $ih = $sub.GetValue('InstallTimeHigh')
                    $il = $sub.GetValue('InstallTimeLow')
                    $it = Convert-FileTimeDwords -High $ih -Low $il
                    $tag = 'Enablement'
                    if ($n -match '(?i)(26H2)') { $tag = '26H2' }
                    elseif ($n -match '(?i)(25H2)') { $tag = '25H2' }
                    elseif ($n -match '(?i)(24H2)') { $tag = '24H2' }
                    $cbsPackages.Add([PSCustomObject]@{
                        Name        = $n
                        Tag         = $tag
                        StateCode   = if ($null -ne $st) { [int]$st } else { -1 }
                        StateLabel  = Get-CbsStateLabel $st
                        InstallTime = $it
                    }) | Out-Null
                } finally {
                    $sub.Close()
                }
            }
        }
        $pkgRoot.Close()
    }
} catch {}
$cbsPackages = @($cbsPackages | Sort-Object -Property InstallTime -Descending)

# 5. SINAL FORENSE C: HISTORICO DO WINDOWS UPDATE (COM)
$wuEvents = New-Object 'System.Collections.Generic.List[object]'
try {
    $session = New-Object -ComObject Microsoft.Update.Session
    $searcher = $session.CreateUpdateSearcher()
    $totalHistory = [int]$searcher.GetTotalHistoryCount()
    if ($totalHistory -gt 0) {
        $take = if ($totalHistory -gt 300) { 300 } else { $totalHistory }
        $history = $searcher.QueryHistory(0, $take)
        foreach ($entry in $history) {
            $title = [string]$entry.Title
            if ([string]::IsNullOrWhiteSpace($title)) { continue }
            if ($title -match '(?i)(26H2|25H2|24H2|enablement|habilita|feature\s+update|atualiza.{1,6}o\s+de\s+recurso|atualiza.{1,6}o\s+do\s+windows\s+11|windows\s+11.{0,24}vers)') {
                $localDate = $null
                try {
                    if ($entry.Date) {
                        $dt = [DateTime]$entry.Date
                        $localDate = if ($dt.Kind -eq [DateTimeKind]::Utc) { $dt.ToLocalTime() } else { [DateTime]::SpecifyKind($dt, [DateTimeKind]::Utc).ToLocalTime() }
                    }
                } catch {}
                $rc = [int]$entry.ResultCode
                $wuEvents.Add([PSCustomObject]@{
                    Date        = $localDate
                    ResultCode  = $rc
                    ResultLabel = Get-WuResultLabel $rc
                    Title       = $title.Trim()
                }) | Out-Null
            }
        }
    }
} catch {}
$wuEvents = @($wuEvents | Sort-Object -Property Date -Descending)

# 6. SINAL FORENSE D: ARTEFATOS DE DISCO E POLITICAS
$artifactPaths = @(
    @{ Label = 'C:\Windows.old'; Path = 'C:\Windows.old' },
    @{ Label = 'C:\$WINDOWS.~BT'; Path = 'C:\$WINDOWS.~BT' },
    @{ Label = 'C:\$Windows.~WS'; Path = 'C:\$Windows.~WS' },
    @{ Label = 'Panther\setupact.log'; Path = 'C:\Windows\Panther\setupact.log' }
)
$foundArtifacts = New-Object 'System.Collections.Generic.List[object]'
foreach ($ap in $artifactPaths) {
    if (Test-Path -LiteralPath $ap.Path) {
        $item = Get-Item -LiteralPath $ap.Path -Force -ErrorAction SilentlyContinue
        if ($null -ne $item) {
            $foundArtifacts.Add([PSCustomObject]@{
                Label        = $ap.Label
                CreationTime = $item.CreationTime
                LastWrite    = $item.LastWriteTime
            }) | Out-Null
        }
    }
}
$foundArtifacts = @($foundArtifacts)

$wuPolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$policyTargetEnabled = $false
$policyTargetInfo = 'Nao definida'
if (Test-Path $wuPolicyPath) {
    $pol = Get-ItemProperty -Path $wuPolicyPath -ErrorAction SilentlyContinue
    if ($null -ne $pol) {
        if ($pol.TargetReleaseVersion -eq 1) { $policyTargetEnabled = $true }
        if ($pol.TargetReleaseVersionInfo) { $policyTargetInfo = ([string]$pol.TargetReleaseVersionInfo).Trim() }
    }
}

# 7. INVENTARIO DE APLICATIVOS (WIN32 + APPX RELEVANTES)
$appsMap = @{}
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
        if ($it.SystemComponent -eq 1) { continue }
        if (-not [string]::IsNullOrWhiteSpace([string]$it.ParentKeyName)) { continue }
        if ($it.ReleaseType -match '^(Update|Hotfix|Security Update)$') { continue }
        if ($name -match '^(Update for|Security Update for|Hotfix for|KB\d{6,})') { continue }
        $ver = if ($it.DisplayVersion) { ([string]$it.DisplayVersion).Trim() } else { '' }
        $pub = if ($it.Publisher) { ([string]$it.Publisher).Trim() } else { '' }
        $key = ($name.ToLowerInvariant() + '|' + $ver.ToLowerInvariant())
        if (-not $appsMap.ContainsKey($key)) {
            $appsMap[$key] = [PSCustomObject]@{
                Name      = $name
                Version   = $ver
                Publisher = $pub
                Source    = $ur.Source
            }
        }
    }
}

$appxAllowPattern = '(?i)(Windows365|RemoteDesktop|CompanyPortal|Teams|Citrix|VMware|Omnissa|Horizon|FortiClient|GlobalProtect|Zscaler|PulseSecure|AnyConnect|Cisco|TOTVS|SmartClient|Protheus|Fluig|Zoom|Slack|OneDrive|Chrome|Firefox|Brave|Adobe|CrowdStrike|SentinelOne|Netskope|Tanium|TeamViewer|AnyDesk|RustDesk|7-Zip|WinRAR|NotepadPlus|VSCode|VisualStudio|Docker|Postman|DBeaver|PgAdmin|Python|Git|Java|Yubico|YubiKey|VirtualBox|Cloudflare)'
$appxSkipPattern = '(?i)(VCLibs|UI\.Xaml|NET\.Native|DirectX|WebView|HEIF|VP9|Webp|RawImage|DesktopAppInstaller|WindowsCalculator|WindowsCamera|WindowsAlarms|WindowsMaps|WindowsSoundRecorder|WindowsFeedbackHub|WindowsCommunicationsApps|MicrosoftSolitaireCollection|BingWeather|BingNews|BingSearch|Xbox|Zune|MixedReality|GetHelp|Getstarted|People|YourPhone|Todos|Paint|ScreenSketch|MicrosoftStickyNotes|WindowsNotepad|WindowsTerminal|SecHealthUI|StorePurchaseApp|WindowsStore|Clipchamp|QuickAssist|PowerAutomateDesktop|Wallet|OfficeHub|SkypeApp|SoundRecorder|LanguageExperiencePack|Speech|CrossDevice|DevHome)'

try {
    $appxItems = @(Get-AppxPackage -ErrorAction SilentlyContinue)
    foreach ($ax in $appxItems) {
        if ($ax.IsFramework) { continue }
        if ([string]$ax.SignatureKind -eq 'System') { continue }
        $axName = [string]$ax.Name
        if ([string]::IsNullOrWhiteSpace($axName)) { continue }
        $isAllowed = ($axName -match $appxAllowPattern)
        if (-not $isAllowed -and ($axName -match $appxSkipPattern)) { continue }
        if (-not $isAllowed -and ($axName -match '^(Microsoft\.|MicrosoftWindows\.)')) { continue }
        $axVer = [string]$ax.Version
        $key = ($axName.ToLowerInvariant() + '|appx')
        if (-not $appsMap.ContainsKey($key)) {
            $appsMap[$key] = [PSCustomObject]@{
                Name      = $axName
                Version   = $axVer
                Publisher = 'Microsoft Store / AppX'
                Source    = 'AppX'
            }
        }
    }
} catch {}

$installedApps = @($appsMap.Values | Sort-Object -Property Name)

# 8. INVENTARIO DE INICIALIZACAO (STARTUP + STARTUPAPPROVED)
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
        $cmd = [string]$p.Value
        $lookup = $p.Name.ToLowerInvariant()
        $status = if ($loc.Map.ContainsKey($lookup)) { $loc.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{
            Name    = $p.Name
            Status  = $status
            Scope   = $loc.Scope
            Command = $cmd.Trim()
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

# 9. CHECAGEM DOS INDICADORES EXCLUSIVOS CLOUD / NORMAL
$cloudAppResults = New-Object 'System.Collections.Generic.List[object]'
$cloudAppHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $AppsExclusivosCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })
    $isFound = ($found.Count -gt 0)
    $detail = if ($isFound) { 'v' + $found[0].Version } else { 'nao instalado' }
    $cloudAppResults.Add([PSCustomObject]@{ Label = $pat; Found = $isFound; Detail = $detail; Kind = 'App' }) | Out-Null
    if ($isFound) { $cloudAppHits.Add($found[0].Name) | Out-Null }
}

$normalAppHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $AppsExclusivosNormal) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })
    foreach ($f in $found) { $normalAppHits.Add($f.Name) | Out-Null }
}

$cloudStartupResults = New-Object 'System.Collections.Generic.List[object]'
$cloudStartupHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $StartupExclusivoCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })
    $isFound = ($found.Count -gt 0)
    $detail = if ($isFound) { $found[0].Status + ' / ' + $found[0].Scope } else { 'nao encontrado' }
    $cloudStartupResults.Add([PSCustomObject]@{ Label = $pat; Found = $isFound; Detail = $detail; Kind = 'Startup' }) | Out-Null
    if ($isFound) { $cloudStartupHits.Add($found[0].Name) | Out-Null }
}

$normalStartupHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $StartupExclusivoNormal) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })
    foreach ($f in $found) { $normalStartupHits.Add($f.Name) | Out-Null }
}

$cloudHitsTotal = $cloudAppHits.Count + $cloudStartupHits.Count
$normalHitsTotal = $normalAppHits.Count + $normalStartupHits.Count

# 10. AVALIACAO DOS SINAIS E VEREDITO FINAL
$sourceWas25H2 = $false
$sourceWasOlder = $false
$sourceOlderVersion = ''
$source25H2Entry = $null
foreach ($so in $sourceOsList) {
    if ($so.DisplayVersion -eq '25H2' -or $so.Build -like '26200.*') {
        $sourceWas25H2 = $true
        if ($null -eq $source25H2Entry) { $source25H2Entry = $so }
    } elseif ($so.DisplayVersion -match '^(24H2|23H2|22H2|21H2)$') {
        $sourceWasOlder = $true
        if ([string]::IsNullOrWhiteSpace($sourceOlderVersion)) { $sourceOlderVersion = $so.DisplayVersion }
    }
}

$ekb26H2PostInstall = $false
$ekb26H2NearInstall = $false
$ekb26H2Entry = $null
foreach ($pkg in $cbsPackages) {
    if ($pkg.Tag -eq '26H2' -and ($pkg.StateCode -eq 112 -or $pkg.StateCode -eq 80)) {
        if ($null -eq $ekb26H2Entry) { $ekb26H2Entry = $pkg }
        if ($null -ne $pkg.InstallTime -and $null -ne $osInstallDate) {
            $diffHours = ($pkg.InstallTime - $osInstallDate).TotalHours
            if ($diffHours -gt 6) {
                $ekb26H2PostInstall = $true
            } else {
                $ekb26H2NearInstall = $true
            }
        } elseif ($null -ne $pkg.InstallTime) {
            $ekb26H2PostInstall = $true
        }
    }
}

$wu26H2Upgrade = $false
$wu26H2Entry = $null
foreach ($we in $wuEvents) {
    if ($we.Title -match '(?i)26H2' -and ($we.ResultCode -eq 2 -or $we.ResultCode -eq 3)) {
        if ($null -eq $wu26H2Entry) { $wu26H2Entry = $we }
        $wu26H2Upgrade = $true
    }
}

$policyPinned25H2 = ($policyTargetEnabled -and $policyTargetInfo -eq '25H2')
$hasWindowsOld = ($null -ne ($foundArtifacts | Where-Object { $_.Label -eq 'C:\Windows.old' } | Select-Object -First 1))
$hasUpgradeEvidence = ($sourceWas25H2 -or $ekb26H2PostInstall -or $wu26H2Upgrade)

$verdictTitle = ''
$verdictSummary = ''
$verdictColor = [ConsoleColor]::White
$verdictCode = 'INDETERMINADO'

if ($displayVersion -eq '25H2') {
    $verdictCode = 'CLOUD'
    $verdictTitle = 'MAQUINA CLOUD (Windows 11 25H2)'
    $verdictColor = [ConsoleColor]::Cyan
    if ($cloudHitsTotal -gt 0) {
        $verdictSummary = 'Windows 11 25H2 + ' + $cloudHitsTotal + ' indicador(es) exclusivo(s) de Cloud confirmado(s).'
    } else {
        $verdictSummary = 'Windows 11 25H2 (perfil Cloud). Nenhum app extra (Yubico/VirtualBox) foi detectado.'
    }
} elseif ($displayVersion -eq '26H2') {
    if ($hasUpgradeEvidence -and $cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_ATUALIZADA'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Origem 25H2 via Windows Update CONFIRMADA + ' + $cloudHitsTotal + ' indicador(es) exclusivo(s) de Cloud.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($hasUpgradeEvidence) {
        $verdictCode = 'CLOUD_ATUALIZADA'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Ha evidencias concretas de que nasceu em 25H2 (Cloud) e foi atualizada para 26H2 pelo Windows Update.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_PELOS_APPS'
        $verdictTitle = 'MAQUINA CLOUD (26H2 COM APPS EXCLUSIVOS CLOUD)'
        $verdictSummary = 'Nao ha rastro de upgrade 25H2->26H2, mas encontrou ' + $cloudHitsTotal + ' indicador(es) exclusivo(s) de Cloud.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($policyPinned25H2) {
        $verdictCode = 'CLOUD_PROVAVEL'
        $verdictTitle = 'PROVAVEL MAQUINA CLOUD (26H2 COM POLITICA 25H2)'
        $verdictSummary = 'Politica TargetReleaseVersion fixada em 25H2. Confira o log completo antes de entregar.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($sourceWasOlder) {
        $verdictCode = 'UPGRADE_ANTERIOR'
        $verdictTitle = ('26H2 ATUALIZADA DE ' + $sourceOlderVersion + ' (CONFERIR)')
        $verdictSummary = ('Source OS indica versao anterior ' + $sourceOlderVersion + '. Valide pelo log completo.')
        $verdictColor = [ConsoleColor]::Yellow
    } else {
        $verdictCode = 'NORMAL'
        $verdictTitle = 'MAQUINA NORMAL (Windows 11 26H2 NATIVA)'
        $verdictSummary = 'Windows 11 26H2 nativo, sem vestigios de 25H2 e sem apps exclusivos de Cloud.'
        $verdictColor = [ConsoleColor]::Green
    }
} else {
    $verdictCode = 'INDETERMINADO'
    $verdictTitle = ('CONFERIR MANUALMENTE (VERSAO ' + $displayVersion + ')')
    $verdictSummary = 'Versao diferente de 25H2 e 26H2. Pressione L para ver o log completo.'
    $verdictColor = [ConsoleColor]::Magenta
}

if ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0) {
    $verdictSummary += ' ALERTA: itens de Cloud e Normal presentes!'
}

# 11. MONTA O RELATORIO COMPLETO EM MEMORIA (PARA [L] VER LOG E [S] SALVAR .TXT)
Add-ReportLine '========================================================================'
Add-ReportLine '   BATHOPEDAR - RESULTADO COMPLETO DA VERIFICACAO (REFRESH TOTVS)'
Add-ReportLine '========================================================================'
Add-ReportLine ''
Add-ReportLine '+----------------------------------------------------------------------+'
Add-ReportLine ('|  VEREDITO : ' + $verdictTitle)
Add-ReportLine ('|  CODIGO   : ' + $verdictCode)
Add-ReportLine '+----------------------------------------------------------------------+'
Add-ReportLine ('  ' + $verdictSummary)

Add-ReportSection '1. IDENTIFICACAO DA MAQUINA E SISTEMA'
Add-ReportKV 'Data da verificacao' (Format-DateBR (Get-Date))
Add-ReportKV 'Hostname' $hostname
Add-ReportKV 'Numero de serie (BIOS)' $serial
Add-ReportKV 'Fabricante / Modelo' ($manufacturer + ' / ' + $model)
Add-ReportKV 'Usuario / Vinculo' ($userName + ' / ' + $joinStatus)
Add-ReportKV 'Executando como Admin' ($(if ($isAdmin) { 'Sim' } else { 'Nao (modo leitura padrao)' }))
Add-ReportKV 'Sistema operacional' $osPrettyName
Add-ReportKV 'Edicao' $editionId
Add-ReportKV 'Versao (DisplayVersion)' $displayVersion
Add-ReportKV 'Build completa' $fullBuild
Add-ReportKV 'BuildLabEx' $buildLabEx
Add-ReportKV 'Data de instalacao SO' (Format-DateBR $osInstallDate)
Add-ReportKV 'Politica versao alvo' ($(if ($policyTargetEnabled) { $policyTargetInfo + ' (ativa)' } else { $policyTargetInfo }))

Add-ReportSection '2. INDICADORES EXCLUSIVOS CLOUD (MAPEAMENTO REAL)'
foreach ($r in $cloudAppResults) {
    Add-ReportLine ('  ' + ($(if ($r.Found) { '[SIM]' } else { '[NAO]' })) + ' [App]     ' + $r.Label.PadRight(36) + ' | ' + $r.Detail)
}
foreach ($r in $cloudStartupResults) {
    Add-ReportLine ('  ' + ($(if ($r.Found) { '[SIM]' } else { '[NAO]' })) + ' [Startup] ' + $r.Label.PadRight(36) + ' | ' + $r.Detail)
}

Add-ReportSection '3. ANALISE DE ORIGEM (25H2 ATUALIZADA PARA 26H2?)'
$s1Text = if ($sourceWas25H2) { 'SIM - Source OS indica 25H2 (' + (Format-DateBR $source25H2Entry.InstallDate) + ')' } else { 'NAO' }
$s2Text = if ($ekb26H2PostInstall) { 'SIM - Enablement 26H2 instalado em ' + (Format-DateBR $ekb26H2Entry.InstallTime) } elseif ($ekb26H2NearInstall) { 'NAO (pre-integrado na data da imagem ISO)' } else { 'NAO' }
$s3Text = if ($wu26H2Upgrade) { 'SIM - ' + (Format-DateBR $wu26H2Entry.Date) + ' (' + $wu26H2Entry.ResultLabel + ')' } else { 'NAO' }
$s4Text = if ($policyPinned25H2) { 'SIM - TargetReleaseVersionInfo = 25H2' } else { 'NAO' }
$s5Text = if ($hasWindowsOld) { 'SIM - Pasta C:\Windows.old presente' } else { 'NAO' }

Add-ReportKV 'Source OS era 25H2' $s1Text
Add-ReportKV 'eKB 26H2 pos-instalacao' $s2Text
Add-ReportKV 'Windows Update -> 26H2' $s3Text
Add-ReportKV 'Politica fixada em 25H2' $s4Text
Add-ReportKV 'Pasta C:\Windows.old' $s5Text

if ($sourceOsList.Count -gt 0) {
    Add-ReportLine ''
    Add-ReportLine '  Historico Source OS no Registro:'
    foreach ($so in $sourceOsList) {
        $txt = '    - ' + $so.DisplayVersion.PadRight(6) + ' | Build ' + $so.Build.PadRight(12) + ' | Instalado: ' + (Format-DateBR $so.InstallDate)
        if (-not [string]::IsNullOrWhiteSpace($so.UpdatedText)) { $txt += ' | ' + $so.UpdatedText }
        Add-ReportLine $txt
    }
}
if ($cbsPackages.Count -gt 0) {
    Add-ReportLine ''
    Add-ReportLine '  Pacotes CBS de Enablement encontrados:'
    foreach ($cp in ($cbsPackages | Select-Object -First 8)) {
        Add-ReportLine ('    - [' + $cp.Tag + '] ' + $cp.StateLabel + ' | Data: ' + (Format-DateBR $cp.InstallTime))
        Add-ReportLine ('      ' + $cp.Name)
    }
}
if ($wuEvents.Count -gt 0) {
    Add-ReportLine ''
    Add-ReportLine '  Historico Windows Update (atualizacoes de recurso):'
    foreach ($we in ($wuEvents | Select-Object -First 10)) {
        Add-ReportLine ('    - ' + (Format-DateBR $we.Date) + ' | ' + $we.ResultLabel + ' | ' + $we.Title)
    }
}
if ($foundArtifacts.Count -gt 0) {
    Add-ReportLine ''
    Add-ReportLine '  Artefatos de atualizacao no disco:'
    foreach ($fa in $foundArtifacts) {
        Add-ReportLine ('    - ' + $fa.Label.PadRight(22) + ' | Criado: ' + (Format-DateBR $fa.CreationTime) + ' | Modif: ' + (Format-DateBR $fa.LastWrite))
    }
}

Add-ReportSection ('4. APLICATIVOS DE INICIALIZACAO (' + $startupItems.Count + ' itens)')
foreach ($si in $startupItems) {
    Add-ReportLine ('  [' + $si.Status.PadRight(10) + '] ' + $si.Scope.PadRight(13) + ' | ' + $si.Name)
    if (-not [string]::IsNullOrWhiteSpace($si.Command)) {
        $cmdShort = if ($si.Command.Length -gt 120) { $si.Command.Substring(0, 120) + '...' } else { $si.Command }
        Add-ReportLine ('                 -> ' + $cmdShort)
    }
}

Add-ReportSection ('5. PROGRAMAS INSTALADOS (' + $installedApps.Count + ' itens)')
foreach ($app in $installedApps) {
    $verText = if ([string]::IsNullOrWhiteSpace($app.Version)) { '-' } else { $app.Version }
    Add-ReportLine ('  - ' + $app.Name + '  |  v' + $verText + '  |  ' + $app.Source)
}

Add-ReportLine ''
Add-ReportLine '========================================================================'
Add-ReportLine '  FIM DO RELATORIO - BatHopedar'
Add-ReportLine '========================================================================'

# 12. FUNCAO DO RESUMO COMPACTO (CABE 100% NA TELA SEM ROLAR)
function Show-CompactResult {
    param([string]$StatusMessage = '')
    try { Clear-Host } catch {}
    Write-Host '========================================================================' -ForegroundColor Cyan
    Write-Host '   BATHOPEDAR - RESULTADO DA VERIFICACAO (REFRESH TOTVS)' -ForegroundColor Cyan
    Write-Host '========================================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '+----------------------------------------------------------------------+' -ForegroundColor $verdictColor
    Write-Host ('|  ' + $verdictTitle.PadRight(68) + '|') -ForegroundColor $verdictColor
    Write-Host '+----------------------------------------------------------------------+' -ForegroundColor $verdictColor
    Write-Host ('  ' + $verdictSummary) -ForegroundColor $verdictColor
    Write-Host ''
    Write-Host ('  Hostname : ' + $hostname.PadRight(20) + ' | Serial  : ' + $serial) -ForegroundColor White
    Write-Host ('  Windows  : ' + ($osPrettyName + ' ' + $displayVersion).PadRight(20) + ' | Build   : ' + $fullBuild) -ForegroundColor White
    Write-Host ('  Modelo   : ' + $model) -ForegroundColor Gray
    Write-Host ('  Instalado: ' + (Format-DateBR $osInstallDate)) -ForegroundColor Gray
    Write-Host ''
    Write-Host '  Indicadores exclusivos de Cloud:' -ForegroundColor White
    foreach ($r in $cloudAppResults) {
        Write-FlagLine -Label $r.Label -Found $r.Found -Detail $r.Detail -FoundColor Cyan
    }
    foreach ($r in $cloudStartupResults) {
        Write-FlagLine -Label ($r.Label + ' (Startup)') -Found $r.Found -Detail $r.Detail -FoundColor Cyan
    }
    Write-Host ''
    Write-Host '  Sinais de update (25H2 -> 26H2):' -ForegroundColor White
    Write-FlagLine -Label 'Source OS era 25H2' -Found $sourceWas25H2 -Detail ($(if ($sourceWas25H2) { Format-DateBR $source25H2Entry.InstallDate } else { 'nao encontrado' })) -FoundColor Yellow
    Write-FlagLine -Label 'eKB 26H2 pos-instalacao' -Found $ekb26H2PostInstall -Detail ($(if ($ekb26H2PostInstall) { Format-DateBR $ekb26H2Entry.InstallTime } elseif ($ekb26H2NearInstall) { 'pre-integrado na ISO' } else { 'nao encontrado' })) -FoundColor Yellow
    Write-FlagLine -Label 'Windows Update -> 26H2' -Found $wu26H2Upgrade -Detail ($(if ($wu26H2Upgrade) { Format-DateBR $wu26H2Entry.Date } else { 'nao encontrado' })) -FoundColor Yellow
    Write-FlagLine -Label 'Politica fixada em 25H2' -Found $policyPinned25H2 -Detail $policyTargetInfo -FoundColor Yellow
    Write-FlagLine -Label 'Pasta C:\Windows.old' -Found $hasWindowsOld -Detail ($(if ($hasWindowsOld) { 'presente' } else { 'ausente' })) -FoundColor Yellow
    Write-Host ''
    Write-Host ('  Total coletado: ' + $installedApps.Count + ' apps | ' + $startupItems.Count + ' itens de startup' + ($(if (-not $isAdmin) { ' | Sem Admin' } else { '' }))) -ForegroundColor DarkGray
    if (-not [string]::IsNullOrWhiteSpace($StatusMessage)) {
        Write-Host ''
        Write-Host ('  ' + $StatusMessage) -ForegroundColor Green
    }
    Write-Host ''
    Write-Host '------------------------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host '  [L] Ver log completo   [S] Salvar .txt no Desktop   [Enter] Sair' -ForegroundColor White
    Write-Host '------------------------------------------------------------------------' -ForegroundColor DarkGray
}

function Save-ReportTxt {
    try {
        $desktop = [Environment]::GetFolderPath('Desktop')
        if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) {
            $desktop = Join-Path $env:USERPROFILE 'Desktop'
        }
        if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) {
            $desktop = $env:TEMP
        }
        $safeHost = ($hostname -replace '[^a-zA-Z0-9_-]', '_')
        $safeSerial = ($serial -replace '[^a-zA-Z0-9_-]', '_')
        $stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
        $fileName = 'Relatorio_' + $safeHost + '_' + $safeSerial + '_' + $stamp + '.txt'
        $outPath = Join-Path $desktop $fileName
        [IO.File]::WriteAllLines($outPath, $script:ReportLines.ToArray(), [Text.UTF8Encoding]::new($true))
        return ('[OK] Relatorio salvo em: ' + $outPath)
    } catch {
        return '[AVISO] Nao foi possivel salvar o arquivo .txt.'
    }
}

# 13. EXIBE O RESUMO DIRETO NA TELA E PERMITE VER LOG OU SALVAR
$statusMsg = ''
while ($true) {
    Show-CompactResult -StatusMessage $statusMsg
    $statusMsg = ''
    $choice = Read-Host '  Opcao'
    if ([string]::IsNullOrWhiteSpace($choice) -or $choice -match '^(x|q|n|sair)$') {
        break
    } elseif ($choice -match '^(l|log|ver)$') {
        try { Clear-Host } catch {}
        foreach ($ln in $script:ReportLines) {
            if ($ln -match '^\|\s*VEREDITO') { Write-Host $ln -ForegroundColor $verdictColor }
            elseif ($ln -match '^===') { Write-Host $ln -ForegroundColor DarkGray }
            elseif ($ln -match '^\s+[1-5]\.\s+') { Write-Host $ln -ForegroundColor White }
            elseif ($ln -match '^\s+\[SIM\]') { Write-Host $ln -ForegroundColor Cyan }
            elseif ($ln -match '^\s+\[ATIVO') { Write-Host $ln -ForegroundColor Green }
            elseif ($ln -match '^\s+\[DESATIVADO') { Write-Host $ln -ForegroundColor DarkYellow }
            else { Write-Host $ln -ForegroundColor Gray }
        }
        Write-Host ''
        [void](Read-Host '  Pressione Enter para voltar ao resumo')
    } elseif ($choice -match '^(s|sim|y|salvar)$') {
        $statusMsg = Save-ReportTxt
    } else {
        $statusMsg = 'Opcao invalida. Digite L (log), S (salvar) ou Enter (sair).'
    }
}

exit 0
