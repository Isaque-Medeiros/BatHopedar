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

echo.
pause
exit /b %EXIT_CODE%

:: __PS1_PAYLOAD_START__
# ==============================================================================
# BatHopedar - Verificador de Maquina Windows (Cloud 25H2 vs Normal 26H2)
# Compativel com Windows PowerShell 5.1 | Somente leitura | Sem alteracoes no SO
# ==============================================================================

# === CONFIG_APPS_START ===
# Edite as listas abaixo (ou gere no site BatHopedar) com trechos do nome dos
# programas ou itens de inicializacao exclusivos de cada perfil.
$AppsExclusivosCloud = @(
    # Ex.: "Windows 365", "Citrix Workspace"
)
$AppsExclusivosNormal = @(
    # Ex.: "Nome do Programa Normal"
)
$StartupExclusivoCloud = @(
    # Ex.: "Nome do Startup Cloud"
)
$StartupExclusivoNormal = @(
    # Ex.: "Nome do Startup Normal"
)
# === CONFIG_APPS_END ===

$ErrorActionPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {}

$script:ReportLines = New-Object 'System.Collections.Generic.List[string]'

function Write-Log {
    param(
        [string]$Text = '',
        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )
    Write-Host $Text -ForegroundColor $Color
    $script:ReportLines.Add($Text) | Out-Null
}

function Write-Section {
    param([string]$Title)
    Write-Log ''
    Write-Log '========================================================================' DarkGray
    Write-Log ("  " + $Title) White
    Write-Log '========================================================================' DarkGray
}

function Write-KV {
    param(
        [string]$Label,
        [string]$Value,
        [ConsoleColor]$ValueColor = [ConsoleColor]::Gray
    )
    $padded = $Label.PadRight(26)
    Write-Host ("  " + $padded + ": ") -NoNewline -ForegroundColor DarkGray
    Write-Host $Value -ForegroundColor $ValueColor
    $script:ReportLines.Add("  " + $padded + ": " + $Value) | Out-Null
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
    param(
        [object]$High,
        [object]$Low
    )
    if ($null -eq $High -or $null -eq $Low) { return $null }
    try {
        # Evita extensao de sinal de DWORD de 32 bits com bit 31 ativo no PowerShell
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

try { Clear-Host } catch {}

Write-Log '========================================================================' Cyan
Write-Log '   BATHOPEDAR - VERIFICACAO DE MAQUINA (CLOUD 25H2 vs NORMAL 26H2)' Cyan
Write-Log '   Coleta de imagem, historico de update, apps e inicializacao' DarkCyan
Write-Log '========================================================================' Cyan
Write-Host '  Analisando registro, pacotes CBS, Windows Update e programas...' -ForegroundColor DarkGray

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
if ($null -ne $wmiOs) {
    $osCaption = [string]$wmiOs.Caption
}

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

# 3. SINAL FORENSE A: SOURCE OS (UPGRADES IN-PLACE / FEATURE UPDATES)
$sourceOsList = New-Object 'System.Collections.Generic.List[object]'
$setupKey = Get-Item -Path 'HKLM:\SYSTEM\Setup' -ErrorAction SilentlyContinue
if ($null -ne $setupKey) {
    $sourceKeys = @(Get-ChildItem -Path 'HKLM:\SYSTEM\Setup' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Source OS*' })
    foreach ($sk in $sourceKeys) {
        $sp = Get-ItemProperty -Path $sk.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $sp) { continue }
        $sDisplay = if ($sp.DisplayVersion) { ([string]$sp.DisplayVersion).Trim() } elseif ($sp.ReleaseId) { ([string]$sp.ReleaseId).Trim() } else { 'N/D' }
        $sBuild = if ($sp.CurrentBuild) { ([string]$sp.CurrentBuild).Trim() } elseif ($sp.CurrentBuildNumber) { ([string]$sp.CurrentBuildNumber).Trim() } else { 'N/D' }
        $sUbr = if ($null -ne $sp.UBR) { [string]$sp.UBR } else { '0' }
        $sDate = if ($sp.InstallDate) { Convert-UnixSeconds $sp.InstallDate } else { $null }
        $sName = $sk.PSChildName
        $updateLabel = ''
        if ($sName -match '\((.+)\)') { $updateLabel = $Matches[1] }
        $sourceOsList.Add([PSCustomObject]@{
            KeyName        = $sName
            UpdatedText    = $updateLabel
            DisplayVersion = $sDisplay
            Build          = ($sBuild + '.' + $sUbr)
            InstallDate    = $sDate
        }) | Out-Null
    }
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

# 5. SINAL FORENSE C: HISTORICO DO WINDOWS UPDATE (COM - FUNCIONA SEM ADMIN)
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

# 6. SINAL FORENSE D: ARTEFATOS DE DISCO E POLITICAS (INTUNE / GPO)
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

$appxAllowPattern = '(?i)(Windows365|RemoteDesktop|CompanyPortal|Teams|Citrix|VMware|Omnissa|Horizon|FortiClient|GlobalProtect|Zscaler|PulseSecure|AnyConnect|Cisco|TOTVS|SmartClient|Protheus|Fluig|Zoom|Slack|OneDrive|Chrome|Firefox|Brave|Adobe|CrowdStrike|SentinelOne|Netskope|Tanium|TeamViewer|AnyDesk|RustDesk|7-Zip|WinRAR|NotepadPlus|VSCode|VisualStudio|Docker|Postman|DBeaver|PgAdmin|Python|Git|Java|Sap|Salesforce|Okta|Duo|Bitwarden|1Password|KeePass|PowerBI)'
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

# 9. COMPARACAO COM LISTAS CONFIGURADAS (OPCIONAL)
$cloudAppHits = New-Object 'System.Collections.Generic.List[string]'
$normalAppHits = New-Object 'System.Collections.Generic.List[string]'
$cloudStartupHits = New-Object 'System.Collections.Generic.List[string]'
$normalStartupHits = New-Object 'System.Collections.Generic.List[string]'

foreach ($pat in $AppsExclusivosCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })
    foreach ($f in $found) { $cloudAppHits.Add($f.Name) | Out-Null }
}
foreach ($pat in $AppsExclusivosNormal) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })
    foreach ($f in $found) { $normalAppHits.Add($f.Name) | Out-Null }
}
foreach ($pat in $StartupExclusivoCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })
    foreach ($f in $found) { $cloudStartupHits.Add($f.Name) | Out-Null }
}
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
    if ($so.DisplayVersion -eq '25H2') {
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

$verdictTitle = ''
$verdictSummary = ''
$verdictColor = [ConsoleColor]::White
$verdictCode = 'INDETERMINADO'

if ($displayVersion -eq '25H2') {
    $verdictCode = 'CLOUD'
    $verdictTitle = 'MAQUINA CLOUD (Windows 11 25H2)'
    $verdictSummary = 'A versao atual da imagem e 25H2, correspondente ao perfil de funcionarios Cloud.'
    $verdictColor = [ConsoleColor]::Cyan
    if ($normalHitsTotal -gt 0 -and $cloudHitsTotal -eq 0) {
        $verdictSummary += ' ATENCAO: foram detectados itens da lista de perfil Normal!'
        $verdictColor = [ConsoleColor]::Magenta
    }
} elseif ($displayVersion -eq '26H2') {
    if ($sourceWas25H2 -or $ekb26H2PostInstall -or $wu26H2Upgrade) {
        $verdictCode = 'CLOUD_ATUALIZADA'
        $verdictTitle = 'MAQUINA CLOUD (ERA 25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Foram encontrados indicios concretos de que esta maquina nasceu em 25H2 (Cloud) e foi atualizada para 26H2 pelo Windows Update.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($policyPinned25H2) {
        $verdictCode = 'CLOUD_PROVAVEL'
        $verdictTitle = 'PROVAVEL MAQUINA CLOUD (26H2 COM POLITICA 25H2)'
        $verdictSummary = 'A maquina esta em 26H2, mas ha politica de TargetReleaseVersion fixada em 25H2. Confira os programas abaixo antes de entregar.'
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($sourceWasOlder) {
        $verdictCode = 'UPGRADE_ANTERIOR'
        $verdictTitle = ('26H2 ATUALIZADA DE ' + $sourceOlderVersion + ' (CONFERIR PERFIL)')
        $verdictSummary = ('Existe historico Source OS da versao ' + $sourceOlderVersion + '. Valide pelos aplicativos e inicializacao abaixo.')
        $verdictColor = [ConsoleColor]::Yellow
    } elseif ($cloudHitsTotal -gt 0 -and $normalHitsTotal -eq 0) {
        $verdictCode = 'CONFLITO_APPS'
        $verdictTitle = 'CONFLITO: 26H2 NATIVA COM APLICATIVOS DE CLOUD'
        $verdictSummary = 'O Windows nao mostra upgrade de 25H2, mas encontrou aplicativos configurados como exclusivos de Cloud.'
        $verdictColor = [ConsoleColor]::Magenta
    } else {
        $verdictCode = 'NORMAL'
        $verdictTitle = 'MAQUINA NORMAL (Windows 11 26H2 NATIVA)'
        $verdictSummary = 'A maquina esta em 26H2 sem evidencias de atualizacao vinda de 25H2. Corresponde ao perfil de funcionarios Normal.'
        $verdictColor = [ConsoleColor]::Green
    }
} else {
    $verdictCode = 'INDETERMINADO'
    $verdictTitle = ('CONFERIR MANUALMENTE (VERSAO ' + $displayVersion + ')')
    $verdictSummary = 'A versao atual nao e 25H2 nem 26H2. Verifique os detalhes do sistema e os programas instalados abaixo.'
    $verdictColor = [ConsoleColor]::Magenta
}

if ($cloudHitsTotal -gt 0 -and $normalHitsTotal -gt 0) {
    $verdictSummary += ' ALERTA: existem itens configurados de Cloud E de Normal ao mesmo tempo!'
}

# ==============================================================================
# SAIDA VISUAL COMPLETA E FORMATADA
# ==============================================================================
try { Clear-Host } catch {}

Write-Log '========================================================================' Cyan
Write-Log '   BATHOPEDAR - RESULTADO DA VERIFICACAO (REFRESH TOTVS)' Cyan
Write-Log '========================================================================' Cyan
Write-Log ''
Write-Log '+----------------------------------------------------------------------+' $verdictColor
Write-Log ('|  VEREDITO : ' + $verdictTitle) $verdictColor
Write-Log ('|  CODIGO   : ' + $verdictCode) $verdictColor
Write-Log '+----------------------------------------------------------------------+' $verdictColor
Write-Log ('  ' + $verdictSummary) $verdictColor

if (-not $isAdmin) {
    Write-Log ''
    Write-Log '  [AVISO] Executado sem privilegio de Administrador. Alguns artefatos' DarkYellow
    Write-Log '  restritos podem nao aparecer, mas registro e Windows Update foram lidos.' DarkYellow
}

Write-Section '1. IDENTIFICACAO DA MAQUINA E SISTEMA'
Write-KV 'Data da verificacao' (Format-DateBR (Get-Date)) White
Write-KV 'Hostname' $hostname White
Write-KV 'Numero de serie (BIOS)' $serial White
Write-KV 'Fabricante / Modelo' ($manufacturer + ' / ' + $model)
Write-KV 'Usuario / Vinculo' ($userName + ' / ' + $joinStatus)
Write-KV 'Executando como Admin' ($(if ($isAdmin) { 'Sim' } else { 'Nao (modo leitura padrao)' }))
Write-KV 'Sistema operacional' $osPrettyName White
Write-KV 'Edicao' $editionId
Write-KV 'Versao (DisplayVersion)' $displayVersion ($(if ($displayVersion -eq '25H2') { [ConsoleColor]::Cyan } elseif ($displayVersion -eq '26H2') { [ConsoleColor]::Green } else { [ConsoleColor]::Yellow }))
Write-KV 'Build completa' $fullBuild
Write-KV 'BuildLabEx' $buildLabEx
Write-KV 'Data de instalacao SO' (Format-DateBR $osInstallDate)
Write-KV 'Politica versao alvo' ($(if ($policyTargetEnabled) { $policyTargetInfo + ' (ativa)' } else { $policyTargetInfo }))

Write-Section '2. ANALISE DE ORIGEM (25H2 ATUALIZADA PARA 26H2?)'
$s1Text = if ($sourceWas25H2) { 'SIM - Source OS indica 25H2 (' + (Format-DateBR $source25H2Entry.InstallDate) + ')' } else { 'NAO' }
$s2Text = if ($ekb26H2PostInstall) { 'SIM - Enablement 26H2 instalado em ' + (Format-DateBR $ekb26H2Entry.InstallTime) } elseif ($ekb26H2NearInstall) { 'NAO (pre-integrado na data da imagem ISO)' } else { 'NAO' }
$s3Text = if ($wu26H2Upgrade) { 'SIM - ' + (Format-DateBR $wu26H2Entry.Date) + ' (' + $wu26H2Entry.ResultLabel + ')' } else { 'NAO' }
$s4Text = if ($policyPinned25H2) { 'SIM - TargetReleaseVersionInfo = 25H2' } else { 'NAO' }
$s5Text = if ($hasWindowsOld) { 'SIM - Pasta C:\Windows.old presente' } else { 'NAO' }

Write-KV 'Source OS era 25H2' $s1Text ($(if ($sourceWas25H2) { [ConsoleColor]::Yellow } else { [ConsoleColor]::DarkGray }))
Write-KV 'eKB 26H2 pos-instalacao' $s2Text ($(if ($ekb26H2PostInstall) { [ConsoleColor]::Yellow } else { [ConsoleColor]::DarkGray }))
Write-KV 'Windows Update -> 26H2' $s3Text ($(if ($wu26H2Upgrade) { [ConsoleColor]::Yellow } else { [ConsoleColor]::DarkGray }))
Write-KV 'Politica fixada em 25H2' $s4Text ($(if ($policyPinned25H2) { [ConsoleColor]::Yellow } else { [ConsoleColor]::DarkGray }))
Write-KV 'Pasta C:\Windows.old' $s5Text ($(if ($hasWindowsOld) { [ConsoleColor]::Yellow } else { [ConsoleColor]::DarkGray }))

if ($sourceOsList.Count -gt 0) {
    Write-Log ''
    Write-Log '  Historico Source OS no Registro:' DarkGray
    foreach ($so in $sourceOsList) {
        $txt = '    - ' + $so.DisplayVersion.PadRight(6) + ' | Build ' + $so.Build.PadRight(12) + ' | Instalado: ' + (Format-DateBR $so.InstallDate)
        if (-not [string]::IsNullOrWhiteSpace($so.UpdatedText)) { $txt += ' | ' + $so.UpdatedText }
        Write-Log $txt Gray
    }
}

if ($cbsPackages.Count -gt 0) {
    Write-Log ''
    Write-Log '  Pacotes CBS de Enablement encontrados:' DarkGray
    foreach ($cp in ($cbsPackages | Select-Object -First 8)) {
        Write-Log ('    - [' + $cp.Tag + '] ' + $cp.StateLabel + ' | Data: ' + (Format-DateBR $cp.InstallTime)) Gray
        Write-Log ('      ' + $cp.Name) DarkGray
    }
}

if ($wuEvents.Count -gt 0) {
    Write-Log ''
    Write-Log '  Historico Windows Update (atualizacoes de recurso):' DarkGray
    foreach ($we in ($wuEvents | Select-Object -First 10)) {
        Write-Log ('    - ' + (Format-DateBR $we.Date) + ' | ' + $we.ResultLabel + ' | ' + $we.Title) Gray
    }
}

if ($foundArtifacts.Count -gt 0) {
    Write-Log ''
    Write-Log '  Artefatos de atualizacao no disco:' DarkGray
    foreach ($fa in $foundArtifacts) {
        Write-Log ('    - ' + $fa.Label.PadRight(22) + ' | Criado: ' + (Format-DateBR $fa.CreationTime) + ' | Modif: ' + (Format-DateBR $fa.LastWrite)) Gray
    }
}

Write-Section '3. VERIFICACAO PELAS LISTAS CONFIGURADAS'
$hasConfiguredLists = ($AppsExclusivosCloud.Count -gt 0 -or $AppsExclusivosNormal.Count -gt 0 -or $StartupExclusivoCloud.Count -gt 0 -or $StartupExclusivoNormal.Count -gt 0)
if (-not $hasConfiguredLists) {
    Write-Log '  Nenhuma lista de apps exclusivos configurada ainda.' DarkGray
    Write-Log '  Dica: use os dois inventarios abaixo (ou o Comparador no site BatHopedar)' DarkGray
    Write-Log '  para descobrir as diferencas entre uma maquina Cloud e uma Normal.' DarkGray
} else {
    Write-KV 'Apps exclusivos Cloud' ($(if ($cloudAppHits.Count -gt 0) { ($cloudAppHits | Select-Object -Unique) -join '; ' } else { 'Nenhum encontrado' })) ($(if ($cloudAppHits.Count -gt 0) { [ConsoleColor]::Cyan } else { [ConsoleColor]::DarkGray }))
    Write-KV 'Apps exclusivos Normal' ($(if ($normalAppHits.Count -gt 0) { ($normalAppHits | Select-Object -Unique) -join '; ' } else { 'Nenhum encontrado' })) ($(if ($normalAppHits.Count -gt 0) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }))
    Write-KV 'Startup exclusivo Cloud' ($(if ($cloudStartupHits.Count -gt 0) { ($cloudStartupHits | Select-Object -Unique) -join '; ' } else { 'Nenhum encontrado' })) ($(if ($cloudStartupHits.Count -gt 0) { [ConsoleColor]::Cyan } else { [ConsoleColor]::DarkGray }))
    Write-KV 'Startup exclusivo Normal' ($(if ($normalStartupHits.Count -gt 0) { ($normalStartupHits | Select-Object -Unique) -join '; ' } else { 'Nenhum encontrado' })) ($(if ($normalStartupHits.Count -gt 0) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }))
}

Write-Section ('4. APLICATIVOS DE INICIALIZACAO (' + $startupItems.Count + ' itens)')
if ($startupItems.Count -eq 0) {
    Write-Log '  Nenhum item de inicializacao encontrado nas chaves Run ou pastas Startup.' DarkGray
} else {
    foreach ($si in $startupItems) {
        $stColor = if ($si.Status -eq 'ATIVO') { [ConsoleColor]::Green } else { [ConsoleColor]::DarkYellow }
        Write-Host ('  [' + $si.Status.PadRight(10) + '] ') -NoNewline -ForegroundColor $stColor
        Write-Host ($si.Scope.PadRight(13) + ' | ' + $si.Name) -ForegroundColor White
        $script:ReportLines.Add('  [' + $si.Status.PadRight(10) + '] ' + $si.Scope.PadRight(13) + ' | ' + $si.Name) | Out-Null
        if (-not [string]::IsNullOrWhiteSpace($si.Command)) {
            $cmdShort = if ($si.Command.Length -gt 120) { $si.Command.Substring(0, 120) + '...' } else { $si.Command }
            Write-Log ('                 -> ' + $cmdShort) DarkGray
        }
    }
}

Write-Section ('5. PROGRAMAS INSTALADOS (' + $installedApps.Count + ' itens)')
if ($installedApps.Count -eq 0) {
    Write-Log '  Nenhum programa listado.' DarkGray
} else {
    foreach ($app in $installedApps) {
        $verText = if ([string]::IsNullOrWhiteSpace($app.Version)) { '-' } else { $app.Version }
        $line = '  - ' + $app.Name + '  |  v' + $verText + '  |  ' + $app.Source
        Write-Log $line Gray
    }
}

Write-Log ''
Write-Log '========================================================================' DarkGray
Write-Log '  FIM DO RELATORIO - BatHopedar' DarkGray
Write-Log '========================================================================' DarkGray
Write-Log ''

# 11. EXPORTACAO OPCIONAL DO RELATORIO EM .TXT
try {
    $ans = Read-Host '  Deseja salvar este relatorio em .txt no Desktop? [S/N]'
    if ($ans -match '^(s|sim|y|yes)$') {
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
        Write-Host ('  [OK] Relatorio salvo em: ' + $outPath) -ForegroundColor Green
    }
} catch {
    Write-Host '  [AVISO] Nao foi possivel salvar o arquivo .txt automaticamente.' -ForegroundColor Yellow
}

exit 0
