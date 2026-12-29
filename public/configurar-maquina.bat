@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
title BATFASTDB4 - Verificador + Instalador + Checklist (Refresh TOTVS)

set "BAT_SELF=%~f0"

:: Solicita elevacao UAC uma unica vez (necessario para BeyondTrust, Office, Printer e DISM)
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

set "TMP_PS1=%TEMP%\batfastdb4_completo_%RANDOM%_%RANDOM%.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:BAT_SELF,[Text.UTF8Encoding]::new($false)); $m='::' + ' __PS1_ALLINONE_START__'; $i=$c.LastIndexOf($m); if($i -lt 0){Write-Error 'Marcador interno nao encontrado.'; exit 1}; $s=$c.Substring($i+$m.Length); [IO.File]::WriteAllText($env:TMP_PS1,$s,[Text.UTF8Encoding]::new($true))"

if errorlevel 1 (
    echo.
    echo   [ERRO] Nao foi possivel preparar o BATFASTDB4 neste computador.
    pause
    exit /b 1
)

:: -STA e obrigatorio para Clipboard, WinForms (Checklist) e UI Automation (Chrome padrao)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%TMP_PS1%"
set "EXIT_CODE=%ERRORLEVEL%"

if exist "%TMP_PS1%" del /q "%TMP_PS1%" >nul 2>&1

exit /b %EXIT_CODE%

:: __PS1_ALLINONE_START__
# ==============================================================================
# BATFASTDB4 - TUDO EM UM (Refresh TOTVS)
#   1) Verificador Cloud (25H2) vs Normal (26H2) + comparacao com planilha
#   2) Trava de divergencia (exige CONFIRMAR)
#   3) Instalacao automatica silenciosa (BeyondTrust, Office/Visio/Project 2013,
#      CloudPrinter e Google Chrome padrao)
#   4) Checklist Humano (Field) em janela flutuante + relatorio .txt unificado
# Compativel com Windows PowerShell 5.1 | Execucao como Administrador
# Nenhuma senha ou chave e salva no codigo ou em disco.
# ==============================================================================

# === CONFIG_APPS_START ===
$AppsExclusivosCloud = @(
    'Yubico Authenticator',
    'YubiKey Manager CLI',
    'Oracle VirtualBox Guest Additions'
)
$AppsExclusivosNormal = @(
)
$StartupExclusivoCloud = @(
    'VBoxTray'
)
$StartupExclusivoNormal = @(
)
# === CONFIG_APPS_END ===

# === CONFIG_PATHS_START ===
$NetworkRoot       = '\\wds-infra'
$NetworkCheckPath  = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026'
$OfficeSetupExe    = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\11 - Office 2013 Standard\Office Standard 2013 with SP1\64 bits\setup.exe'
$BeyondSourceDir   = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\BeyondTrust\BeyondTrust\BeyondTrust\Agente Beyond 0909'
$VisioSetupExe     = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\Visio\Visio Standard 2013\Visio Standard 2013\setup.exe'
$ProjectSetupExe   = '\\wds-infra\Ferramentas_de_Seguranca\REFRESH 2026\12 - Project Standard 2013 with SP1\64 bits\setup.exe'
$PrinterServer     = '\\10.171.59.83'
$PrinterShareName  = ''   # Vazio = detecta automaticamente via net view (ex: 'CloudPrinter')
$MaxRetries        = 5
$RetryWaitSeconds  = 5
# === CONFIG_PATHS_END ===

$ErrorActionPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
} catch {}

# Estado global
$script:ReportLines            = New-Object 'System.Collections.Generic.List[string]'
$script:InstallLogLines        = New-Object 'System.Collections.Generic.List[string]'
$script:InstallResults         = New-Object 'System.Collections.Generic.List[object]'
$script:ChecklistResults       = New-Object 'System.Collections.Generic.List[object]'
$script:MountedShares          = New-Object 'System.Collections.Generic.List[string]'
$script:DivergenceOverrideNote = ''
$script:NetUser                = $null
$script:NetSecurePass          = $null
$script:NeedsReboot            = $false

# ==============================================================================
# MOTOR VISUAL ESTILO GEMINI CLI (ASCII PURO -> ZERO MOJIBAKE + TRUECOLOR ANSI)
# ==============================================================================
$script:G_TL    = [string][char]0x256D
$script:G_TR    = [string][char]0x256E
$script:G_BR    = [string][char]0x256F
$script:G_BL    = [string][char]0x2570
$script:G_H     = [string][char]0x2500
$script:G_V     = [string][char]0x2502
$script:G_FULL  = [string][char]0x2588
$script:G_LIGHT = [string][char]0x2591
$script:G_DOT_F = [string][char]0x25CF
$script:G_DOT_E = [string][char]0x25CB
$script:G_OK    = [string][char]0x2713
$script:G_FAIL  = [string][char]0x2717
$script:G_STAR  = [string][char]0x2726
$script:G_PLAY  = [string][char]0x25B6
$script:G_MID   = [string][char]0x00B7
$script:G_CROSS = [string][char]0x253C
$script:G_UB    = [string][char]0x2580
$script:G_LB    = [string][char]0x2584

$script:ESC = [string][char]27
$script:UseVt = $false
if ([string]::IsNullOrEmpty($env:NO_COLOR)) {
    try {
        $vtCode = @'
using System;
using System.Runtime.InteropServices;
public static class BatVtHelper {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr GetStdHandle(int nStdHandle);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
    public static bool Enable() {
        IntPtr h = GetStdHandle(-11);
        if (h == IntPtr.Zero || h == new IntPtr(-1)) return false;
        uint mode;
        if (!GetConsoleMode(h, out mode)) return false;
        if ((mode & 0x0004) != 0) return true;
        return SetConsoleMode(h, mode | 0x0004);
    }
}
'@
        Add-Type -TypeDefinition $vtCode -ErrorAction Stop
        $script:UseVt = [BatVtHelper]::Enable()
    } catch {
        $script:UseVt = $false
    }
}

$script:Palette = @{
    Reset   = "$($script:ESC)[0m"
    Bold    = "$($script:ESC)[1m"
    Muted   = "$($script:ESC)[38;2;110;122;144m"
    Border  = "$($script:ESC)[38;2;88;104;132m"
    Text    = "$($script:ESC)[38;2;226;232;240m"
    White   = "$($script:ESC)[38;2;248;250;252m"
    Cyan    = "$($script:ESC)[38;2;56;189;248m"
    Green   = "$($script:ESC)[38;2;52;211;153m"
    Yellow  = "$($script:ESC)[38;2;251;191;36m"
    Red     = "$($script:ESC)[38;2;248;113;113m"
    BgRed   = "$($script:ESC)[48;2;69;19;26m"
    BgGreen = "$($script:ESC)[48;2;12;53;42m"
    BgAmber = "$($script:ESC)[48;2;61;43;11m"
    BgCyan  = "$($script:ESC)[48;2;13;45;68m"
}

function ConvertTo-Ansi {
    param([string]$Text, [string]$Fg = '', [string]$Bg = '', [switch]$Bold)
    if (-not $script:UseVt) { return $Text }
    $prefix = ''
    if ($Bold) { $prefix += $script:Palette.Bold }
    if ($Bg -and $script:Palette.ContainsKey($Bg)) { $prefix += $script:Palette[$Bg] }
    if ($Fg -and $script:Palette.ContainsKey($Fg)) { $prefix += $script:Palette[$Fg] }
    if (-not $prefix) { return $Text }
    return ($prefix + $Text + $script:Palette.Reset)
}

function Get-VisibleLen {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    return ($Text -replace '\x1b\[[0-9;]*m', '').Length
}

function Cut-Text {
    param([string]$Text, [int]$MaxLen)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $clean = ($Text -replace '[\r\n\t]+', ' ').Trim()
    if ($clean.Length -le $MaxLen) { return $clean }
    if ($MaxLen -le 3) { return $clean.Substring(0, [Math]::Max(0, $MaxLen)) }
    return ($clean.Substring(0, $MaxLen - 3) + '...')
}

function Pad-Visible {
    param([string]$Text, [int]$Width)
    $len = Get-VisibleLen $Text
    if ($len -ge $Width) { return $Text }
    return ($Text + (' ' * ($Width - $len)))
}

function Write-GradientLine {
    param([string]$Text, [ConsoleColor]$FallbackColor = [ConsoleColor]::Cyan, [switch]$Bold)
    if (-not $script:UseVt -or [string]::IsNullOrEmpty($Text)) {
        Write-Host $Text -ForegroundColor $FallbackColor
        return
    }
    $len = [Math]::Max(1, $Text.Length - 1)
    $sb = New-Object 'System.Text.StringBuilder'
    if ($Bold) { [void]$sb.Append($script:Palette.Bold) }
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        if ($ch -eq ' ') { [void]$sb.Append(' '); continue }
        $t = $i / [double]$len
        if ($t -lt 0.5) {
            $u = $t * 2.0
            $r = [int](71  + (142 - 71)  * $u)
            $g = [int](150 + (120 - 150) * $u)
            $b = [int](227 + (214 - 227) * $u)
        } else {
            $u = ($t - 0.5) * 2.0
            $r = [int](142 + (195 - 142) * $u)
            $g = [int](120 + (103 - 120) * $u)
            $b = [int](214 + (127 - 214) * $u)
        }
        [void]$sb.Append("$($script:ESC)[38;2;$r;$g;${b}m$ch")
    }
    [void]$sb.Append($script:Palette.Reset)
    Write-Host $sb.ToString()
}

function Get-LogoLines {
    $F = $script:G_FULL; $U = $script:G_UB; $L = $script:G_LB
    $S = $script:G_STAR; $C = $script:G_CROSS; $H = $script:G_H
    return @(
        ("   $S   $F$U$U$L $F$U$U$F $U$U$F$U$U $F$U$U$U $F$U$U$F $F$U$U$U $U$U$F$U$U $F$U$U$L $F$U$U$L $F  $F"),
        ("  $H$C$H  $F$U$U$L $F$L$L$F   $F   $F$U$U  $F$L$L$F $U$U$U$F   $F   $F  $F $F$U$U$L $F$L$L$F"),
        ("   $S   $U$U$U$U $U  $U   $U   $U    $U  $U $U$U$U$U   $U   $U$U$U  $U$U$U$U    $U")
    )
}

function Get-BoxTop {
    param([string]$Title = '', [int]$Width = 74, [string]$BorderKey = 'Border', [string]$TitleKey = 'White')
    $inner = $Width - 2
    if ([string]::IsNullOrEmpty($Title)) {
        return (ConvertTo-Ansi ($script:G_TL + ($script:G_H * $inner) + $script:G_TR) $BorderKey)
    }
    $t = ' ' + $Title + ' '
    $rem = [Math]::Max(0, $inner - 1 - $t.Length)
    return ((ConvertTo-Ansi ($script:G_TL + $script:G_H) $BorderKey) +
            (ConvertTo-Ansi $t $TitleKey -Bold) +
            (ConvertTo-Ansi (($script:G_H * $rem) + $script:G_TR) $BorderKey))
}

function Get-BoxLine {
    param([string]$Content, [int]$Width = 74, [string]$BorderKey = 'Border', [string]$BgKey = '')
    $inner = $Width - 2
    $vis = Get-VisibleLen $Content
    if ($vis -gt $inner) {
        $plain = Cut-Text ($Content -replace '\x1b\[[0-9;]*m', '') $inner
        $padded = Pad-Visible $plain $inner
    } else {
        $padded = $Content + (' ' * ($inner - $vis))
    }
    $b = ConvertTo-Ansi $script:G_V $BorderKey
    if ($script:UseVt -and $BgKey) {
        $bgSeq = $script:Palette[$BgKey]
        $innerFixed = $padded -replace '\x1b\[0m', ($script:Palette.Reset + $bgSeq)
        return ($b + $bgSeq + $innerFixed + $script:Palette.Reset + $b)
    }
    return ($b + $padded + $b)
}

function Get-BoxBot {
    param([int]$Width = 74, [string]$BorderKey = 'Border')
    return (ConvertTo-Ansi ($script:G_BL + ($script:G_H * ($Width - 2)) + $script:G_BR) $BorderKey)
}

function Write-VtOrColor {
    param([string]$Line, [ConsoleColor]$FallbackColor = [ConsoleColor]::Gray)
    if ($script:UseVt) { Write-Host $Line }
    else { Write-Host ($Line -replace '\x1b\[[0-9;]*m', '') -ForegroundColor $FallbackColor }
}

function Get-MeterBar {
    param([int]$Current, [int]$Max, [int]$BarLen = 16, [string]$FillKey = 'Cyan', [string]$EmptyKey = 'Muted')
    $safeMax = [Math]::Max(1, $Max)
    $filled = [int][Math]::Round(([Math]::Min($safeMax, [Math]::Max(0, $Current)) / [double]$safeMax) * $BarLen)
    $empty = $BarLen - $filled
    return ((ConvertTo-Ansi ($script:G_FULL * $filled) $FillKey) + (ConvertTo-Ansi ($script:G_LIGHT * $empty) $EmptyKey))
}

function Show-LogoHeader {
    try { Clear-Host } catch {}
    Write-Host ''
    foreach ($ln in (Get-LogoLines)) {
        Write-GradientLine -Text $ln -FallbackColor Cyan -Bold
    }
    $sub = '   Verificador ' + $script:G_MID + ' Instalador ' + $script:G_MID + ' Checklist Field  (Refresh TOTVS)'
    Write-VtOrColor (ConvertTo-Ansi $sub 'Muted') DarkGray
    Write-Host ''
}

function Show-InstallBanner {
    param([int]$Percent = -1, [string]$StepLabel = '')
    try { Clear-Host } catch {}
    $hdr = '  ' + $script:G_STAR + ' BATFASTDB4  ' + $script:G_MID + '  Instalacao Automatizada  ' + $script:G_MID + '  Refresh TOTVS'
    Write-GradientLine -Text $hdr -FallbackColor Cyan -Bold
    Write-VtOrColor (ConvertTo-Ansi ('  Maquina: ' + $hostname + '  ' + $script:G_MID + '  Serial BIOS: ' + $serial + '  ' + $script:G_MID + '  Admin') 'Muted') DarkGray
    if ($Percent -ge 0) {
        $clamped = [Math]::Max(0, [Math]::Min(100, $Percent))
        $filled = [int][Math]::Floor($clamped / 5)
        $empty = 20 - $filled
        $bar = (ConvertTo-Ansi ($script:G_FULL * $filled) 'Cyan') + (ConvertTo-Ansi ($script:G_LIGHT * $empty) 'Muted')
        Write-VtOrColor ('  Progresso: [' + $bar + '] ' + ($clamped.ToString().PadLeft(3)) + '%  ' + (ConvertTo-Ansi (Cut-Text $StepLabel 36) 'White')) White
    }
    Write-Host ''
}

function Write-ScanStep {
    param([string]$Label, [bool]$Done = $true)
    if ($Done) {
        Write-VtOrColor ((ConvertTo-Ansi ('  ' + $script:G_OK + '  ') 'Green' -Bold) + (ConvertTo-Ansi $Label 'Text')) Green
    } else {
        Write-VtOrColor ((ConvertTo-Ansi ('  ' + $script:G_DOT_F + '  ') 'Cyan' -Bold) + (ConvertTo-Ansi $Label 'Muted')) Cyan
    }
}

function Write-InfoLog {
    param([string]$Text = '', [ConsoleColor]$Color = [ConsoleColor]::Gray)
    Write-Host $Text -ForegroundColor $Color
    $script:InstallLogLines.Add('[' + (Get-Date).ToString('HH:mm:ss') + '] ' + $Text) | Out-Null
}

function Add-InstallResult {
    param([string]$Task, [string]$Status, [string]$Detail)
    $script:InstallResults.Add([PSCustomObject]@{ Task = $Task; Status = $Status; Detail = $Detail }) | Out-Null
}

function Read-YesNo {
    param([string]$Prompt, [bool]$DefaultYes = $false)
    $hint = if ($DefaultYes) { '[S/n]' } else { '[s/N]' }
    while ($true) {
        $ans = (Read-Host ('  ' + $Prompt + ' ' + $hint)).Trim()
        if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
        if ($ans -match '^(s|sim|y|yes)$') { return $true }
        if ($ans -match '^(n|nao|no)$') { return $false }
        Write-Host '  Digite S para Sim ou N para Nao.' -ForegroundColor DarkYellow
    }
}

function Test-ColumnYes {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
    $v = $Value.Trim()
    $chk = [string][char]0x2713
    if ($v -eq $chk) { return $true }
    return ($v -match '(?i)^(s|sim|y|yes|x|ok|true|verdadeiro|1)$|^(instalar|manter|sim\b|yes\b)')
}

function ConvertFrom-SecureToPlain {
    param([Security.SecureString]$Secure)
    if ($null -eq $Secure) { return $null }
    $ptr = [IntPtr]::Zero
    try {
        $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    } finally {
        if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
    }
}

# ==============================================================================
# UTILITARIOS FORENSES, RELATORIO E LEITURA DE PLANILHA
# ==============================================================================
function Add-ReportLine    { param([string]$Text = '') $script:ReportLines.Add($Text) | Out-Null }
function Add-ReportSection {
    param([string]$Title)
    Add-ReportLine ''
    Add-ReportLine '========================================================================'
    Add-ReportLine ('  ' + $Title)
    Add-ReportLine '========================================================================'
}
function Add-ReportKV { param([string]$Label, [string]$Value) Add-ReportLine ('  ' + $Label.PadRight(26) + ': ' + $Value) }

function Format-DateBR {
    param([object]$DateObj)
    if ($null -eq $DateObj) { return 'N/D' }
    try { return ([DateTime]$DateObj).ToString('dd/MM/yyyy HH:mm:ss') } catch { return 'N/D' }
}

function Convert-UnixSeconds {
    param([object]$Unix)
    if ($null -eq $Unix) { return $null }
    try {
        $u = [int64]$Unix
        if ($u -le 0) { return $null }
        return [DateTimeOffset]::FromUnixTimeSeconds($u).LocalDateTime
    } catch { return $null }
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
    } catch { return $null }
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
            if (([int]$bytes[0] -band 1) -eq 1) { $map[$p.Name.ToLowerInvariant()] = 'DESATIVADO' }
            else { $map[$p.Name.ToLowerInvariant()] = 'ATIVO' }
        }
    }
    return $map
}

function Get-NormalizedVersionText {
    param([string]$ProductName, [int]$BuildNumber, [string]$OsCaption)
    $base = $ProductName
    if ([string]::IsNullOrWhiteSpace($base)) { $base = $OsCaption }
    if ($BuildNumber -ge 22000 -and $base -match 'Windows 10') { $base = $base -replace 'Windows 10', 'Windows 11' }
    if (-not [string]::IsNullOrWhiteSpace($OsCaption) -and $OsCaption -match 'Windows 11') {
        return ($OsCaption -replace '^Microsoft\s+', '').Trim()
    }
    return $base.Trim()
}

function Split-TsvRows {
    param([string]$RawText)
    $rows = New-Object 'System.Collections.Generic.List[object]'
    if ([string]::IsNullOrEmpty($RawText)) { return $rows }
    $currentRow = New-Object 'System.Collections.Generic.List[string]'
    $sb = New-Object 'System.Text.StringBuilder'
    $inQuotes = $false
    $len = $RawText.Length
    for ($i = 0; $i -lt $len; $i++) {
        $ch = $RawText[$i]
        if ($inQuotes) {
            if ($ch -eq '"') {
                if (($i + 1) -lt $len -and $RawText[$i + 1] -eq '"') { [void]$sb.Append('"'); $i++ }
                else { $inQuotes = $false }
            } else { [void]$sb.Append($ch) }
        } else {
            if ($ch -eq '"' -and $sb.Length -eq 0) { $inQuotes = $true }
            elseif ($ch -eq "`t") { $currentRow.Add($sb.ToString()) | Out-Null; [void]$sb.Clear() }
            elseif ($ch -eq "`r") {
                if (($i + 1) -lt $len -and $RawText[$i + 1] -eq "`n") { $i++ }
                $currentRow.Add($sb.ToString()) | Out-Null; [void]$sb.Clear()
                $hasAny = $false
                foreach ($cell in $currentRow) { if (-not [string]::IsNullOrWhiteSpace($cell)) { $hasAny = $true; break } }
                if ($hasAny) { $rows.Add($currentRow.ToArray()) | Out-Null }
                $currentRow = New-Object 'System.Collections.Generic.List[string]'
            } elseif ($ch -eq "`n") {
                $currentRow.Add($sb.ToString()) | Out-Null; [void]$sb.Clear()
                $hasAny = $false
                foreach ($cell in $currentRow) { if (-not [string]::IsNullOrWhiteSpace($cell)) { $hasAny = $true; break } }
                if ($hasAny) { $rows.Add($currentRow.ToArray()) | Out-Null }
                $currentRow = New-Object 'System.Collections.Generic.List[string]'
            } else { [void]$sb.Append($ch) }
        }
    }
    if ($sb.Length -gt 0 -or $currentRow.Count -gt 0) {
        $currentRow.Add($sb.ToString()) | Out-Null
        $hasAny = $false
        foreach ($cell in $currentRow) { if (-not [string]::IsNullOrWhiteSpace($cell)) { $hasAny = $true; break } }
        if ($hasAny) { $rows.Add($currentRow.ToArray()) | Out-Null }
    }
    return $rows
}

function Get-ClipboardHtmlRows {
    $rows = New-Object 'System.Collections.Generic.List[object]'
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        if (-not [System.Windows.Forms.Clipboard]::ContainsText([System.Windows.Forms.TextDataFormat]::Html)) { return $rows }
        $html = [System.Windows.Forms.Clipboard]::GetText([System.Windows.Forms.TextDataFormat]::Html)
        if ([string]::IsNullOrWhiteSpace($html)) { return $rows }
        foreach ($tr in [regex]::Matches($html, '(?is)<tr\b[^>]*>(.*?)</tr>')) {
            $cells = New-Object 'System.Collections.Generic.List[string]'
            foreach ($cm in [regex]::Matches($tr.Groups[1].Value, '(?is)<t[dh]\b[^>]*>(.*?)</t[dh]>')) {
                $inner = [regex]::Replace($cm.Groups[1].Value, '(?is)<br\s*/?>', ' ')
                $inner = [regex]::Replace($inner, '(?is)<[^>]+>', '')
                $inner = [System.Net.WebUtility]::HtmlDecode($inner)
                $inner = [regex]::Replace($inner, '\s+', ' ').Trim()
                $cells.Add($inner) | Out-Null
            }
            if ($cells.Count -gt 0) { $rows.Add($cells.ToArray()) | Out-Null }
        }
    } catch {}
    return $rows
}

function Get-UserProfileFromText {
    param([string]$PadraoRaw)
    if ([string]::IsNullOrWhiteSpace($PadraoRaw)) { return 'INDEFINIDO' }
    if ($PadraoRaw -match '(?i)(cloud|25h2|vdi|yubico|yubikey)') { return 'CLOUD' }
    if ($PadraoRaw -match '(?i)(normal|tradicional|comum|26h2|standard)') { return 'NORMAL' }
    return 'INDEFINIDO'
}

function ConvertTo-SpreadsheetUser {
    param([string]$RawText)
    if ([string]::IsNullOrWhiteSpace($RawText)) { return $null }
    $tsvRows = @(Split-TsvRows -RawText $RawText)
    $bestRow = $null
    if ($tsvRows.Count -gt 0) {
        $valid = @($tsvRows | Where-Object { $_.Count -ge 16 })
        if ($valid.Count -ge 1) { $bestRow = $valid[$valid.Count - 1] }
    }
    if ($null -eq $bestRow) { return $null }

    $email          = if ($bestRow.Count -gt 2)  { $bestRow[2].Trim() }  else { 'N/D' }
    $nome           = if ($bestRow.Count -gt 3)  { $bestRow[3].Trim() }  else { 'N/D' }
    $padrao         = if ($bestRow.Count -gt 7)  { $bestRow[7].Trim() }  else { 'N/D' }
    $modelo         = if ($bestRow.Count -gt 14) { $bestRow[14].Trim() } else { 'N/D' }
    $seriePlanilha  = if ($bestRow.Count -gt 15) { $bestRow[15].Trim() } else { '' }
    $patrimonio     = if ($bestRow.Count -gt 16) { $bestRow[16].Trim() } else { 'N/D' }
    $beyondTrust    = if ($bestRow.Count -gt 19) { $bestRow[19].Trim() } else { '' }
    $pacoteOffice   = if ($bestRow.Count -gt 20) { $bestRow[20].Trim() } else { '' }
    $webAgent       = if ($bestRow.Count -gt 21) { $bestRow[21].Trim() } else { '' }
    $fieldResp      = if ($bestRow.Count -gt 22) { $bestRow[22].Trim() } else { '' }

    return [PSCustomObject]@{
        Source        = 'Planilha'
        Nome          = $nome
        Email         = $email
        Padrao        = $padrao
        Modelo        = $modelo
        SeriePlanilha = $seriePlanilha
        Patrimonio    = $patrimonio
        BeyondTrust   = $beyondTrust
        PacoteOffice  = $pacoteOffice
        WebAgent      = $webAgent
        FieldResp     = $fieldResp
        ExpectedType  = (Get-UserProfileFromText -PadraoRaw $padrao)
        ColsCount     = $bestRow.Count
    }
}

function Get-SpreadsheetUserFromClipboard {
    $plain = ''
    try {
        $plain = Get-Clipboard -Raw -ErrorAction Stop
    } catch {
        try {
            Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
            $plain = [System.Windows.Forms.Clipboard]::GetText([System.Windows.Forms.TextDataFormat]::UnicodeText)
        } catch {}
    }

    $parsed = ConvertTo-SpreadsheetUser -RawText $plain
    if ($null -ne $parsed) { return $parsed }

    $htmlRows = @(Get-ClipboardHtmlRows)
    $validHtml = @($htmlRows | Where-Object { $_.Count -ge 16 })
    if ($validHtml.Count -ge 1) {
        $joined = ($validHtml[$validHtml.Count - 1] -join "`t")
        return (ConvertTo-SpreadsheetUser -RawText $joined)
    }
    return $null
}

function Request-UserInfo {
    param([bool]$AutoAcceptClipboard = $true)
    $user = $null
    if ($AutoAcceptClipboard) {
        $autoClip = Get-SpreadsheetUserFromClipboard
        if ($null -ne $autoClip) { $user = $autoClip }
    }

    $pasteError = ''
    while ($null -eq $user) {
        Show-LogoHeader
        Write-VtOrColor (Get-BoxTop 'Dados da planilha (ou escolha rapida)' 74 'Border' 'Cyan') Cyan
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi 'Cole a linha da planilha direto aqui' 'White' -Bold) + ' e aperte ' + (ConvertTo-Ansi '[ENTER]' 'Cyan' -Bold)) 74) Gray
        Write-VtOrColor (Get-BoxLine ('  OU escolha rapido:  ' + (ConvertTo-Ansi '[C]' 'Cyan' -Bold) + ' Cloud   ' + (ConvertTo-Ansi '[N]' 'Green' -Bold) + ' Normal   ' + (ConvertTo-Ansi '[S]' 'Muted') + ' So maquina') 74) Gray
        Write-VtOrColor (Get-BoxBot 74) DarkGray
        if (-not [string]::IsNullOrWhiteSpace($pasteError)) {
            Write-Host ''
            Write-VtOrColor ('  ' + (ConvertTo-Ansi $pasteError 'Yellow')) Yellow
            $pasteError = ''
        }
        Write-Host ''
        $rawAns = Read-Host '  Cole aqui (ou C / N / S / Enter = ler Ctrl+C)'
        $ans = if ($null -ne $rawAns) { $rawAns.Trim() } else { '' }

        if ($ans -match '^(?i)c(loud)?$') {
            return [PSCustomObject]@{
                Source = 'Manual'; Nome = 'Nao informado'; Email = 'N/D'; Padrao = 'Cloud'
                Modelo = 'N/D'; SeriePlanilha = ''; Patrimonio = 'N/D'; BeyondTrust = ''; PacoteOffice = ''
                WebAgent = ''; FieldResp = ''; ExpectedType = 'CLOUD'; ColsCount = 0
            }
        } elseif ($ans -match '^(?i)n(ormal)?$') {
            return [PSCustomObject]@{
                Source = 'Manual'; Nome = 'Nao informado'; Email = 'N/D'; Padrao = 'Normal'
                Modelo = 'N/D'; SeriePlanilha = ''; Patrimonio = 'N/D'; BeyondTrust = ''; PacoteOffice = ''
                WebAgent = ''; FieldResp = ''; ExpectedType = 'NORMAL'; ColsCount = 0
            }
        } elseif ($ans -match '^(?i)s(o)?$') {
            return [PSCustomObject]@{
                Source = 'Consulta'; Nome = '-'; Email = '-'; Padrao = '-'
                Modelo = '-'; SeriePlanilha = ''; Patrimonio = '-'; BeyondTrust = ''; PacoteOffice = ''
                WebAgent = ''; FieldResp = ''; ExpectedType = 'NAO_INFORMADO'; ColsCount = 0
            }
        } elseif ([string]::IsNullOrWhiteSpace($ans)) {
            $clipNow = Get-SpreadsheetUserFromClipboard
            if ($null -ne $clipNow) {
                $user = $clipNow
            } else {
                return [PSCustomObject]@{
                    Source = 'Consulta'; Nome = '-'; Email = '-'; Padrao = '-'
                    Modelo = '-'; SeriePlanilha = ''; Patrimonio = '-'; BeyondTrust = ''; PacoteOffice = ''
                    WebAgent = ''; FieldResp = ''; ExpectedType = 'NAO_INFORMADO'; ColsCount = 0
                }
            }
        } else {
            $pastedUser = ConvertTo-SpreadsheetUser -RawText $rawAns
            if ($null -ne $pastedUser) {
                $user = $pastedUser
            } else {
                $clipFallback = Get-SpreadsheetUserFromClipboard
                if ($null -ne $clipFallback) {
                    $user = $clipFallback
                } else {
                    $pasteError = '! Nao reconheci a linha colada. Copie a linha toda da planilha ou digite C, N ou S.'
                }
            }
        }
    }

    if ($null -ne $user -and $user.ExpectedType -eq 'INDEFINIDO') {
        Show-LogoHeader
        Write-VtOrColor (Get-BoxTop 'Confirmar perfil do usuario' 74 'Yellow' 'Yellow') Yellow
        Write-VtOrColor (Get-BoxLine ('  Planilha lida: ' + (Cut-Text $user.Nome 52)) 74 'Yellow') White
        Write-VtOrColor (Get-BoxLine ('  Coluna Padrao: "' + (Cut-Text $user.Padrao 46) + '" (ambiguo)') 74 'Yellow') Yellow
        Write-VtOrColor (Get-BoxLine ('  Informe o perfil esperado:  ' + (ConvertTo-Ansi '[C]' 'Cyan' -Bold) + ' Cloud   ' + (ConvertTo-Ansi '[N]' 'Green' -Bold) + ' Normal   ' + (ConvertTo-Ansi '[Enter]' 'Muted') + ' Pular') 74 'Yellow') Gray
        Write-VtOrColor (Get-BoxBot 74 'Yellow') Yellow
        Write-Host ''
        $pk = (Read-Host '  Perfil do usuario (C/N)').Trim()
        if ($pk -match '^(?i)c') { $user.ExpectedType = 'CLOUD' }
        elseif ($pk -match '^(?i)n') { $user.ExpectedType = 'NORMAL' }
        else { $user.ExpectedType = 'NAO_INFORMADO' }
    }
    return $user
}

# ==============================================================================
# 1. COLETA FORENSE (VERIFICADOR CLOUD 25H2 vs NORMAL 26H2)
# ==============================================================================
Show-LogoHeader

$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$hostname     = $env:COMPUTERNAME
$userName     = $env:USERNAME
$serial       = 'N/D'
$manufacturer = 'N/D'
$model        = 'N/D'
$osCaption    = ''
$joinStatus   = 'N/D'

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
Write-ScanStep 'Identidade da maquina, BIOS e vinculo AD/Entra ID' $true

$cvPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$cv = Get-ItemProperty -Path $cvPath -ErrorAction SilentlyContinue
$productNameRaw  = if ($cv) { [string]$cv.ProductName } else { '' }
$displayVersion  = if ($cv -and $cv.DisplayVersion) { ([string]$cv.DisplayVersion).Trim() } else { 'N/D' }
$editionId       = if ($cv -and $cv.EditionID) { ([string]$cv.EditionID).Trim() } else { 'N/D' }
$currentBuildStr = if ($cv -and $cv.CurrentBuild) { ([string]$cv.CurrentBuild).Trim() } else { '0' }
$currentBuildNum = 0
[int]::TryParse($currentBuildStr, [ref]$currentBuildNum) | Out-Null
$ubr           = if ($cv -and $null -ne $cv.UBR) { [string]$cv.UBR } else { '0' }
$buildLabEx    = if ($cv -and $cv.BuildLabEx) { ([string]$cv.BuildLabEx).Trim() } else { 'N/D' }
$osInstallDate = if ($cv -and $cv.InstallDate) { Convert-UnixSeconds $cv.InstallDate } else { $null }
$osPrettyName  = Get-NormalizedVersionText -ProductName $productNameRaw -BuildNumber $currentBuildNum -OsCaption $osCaption
$fullBuild     = $currentBuildStr + '.' + $ubr
Write-ScanStep ('Versao atual do Windows (' + $displayVersion + ' / Build ' + $fullBuild + ')') $true

# Source OS
$sourceOsList = New-Object 'System.Collections.Generic.List[object]'
foreach ($sk in @(Get-ChildItem -Path 'HKLM:\SYSTEM\Setup' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Source OS*' })) {
    $sp = Get-ItemProperty -Path $sk.PSPath -ErrorAction SilentlyContinue
    if ($null -eq $sp) { continue }
    $sDisplay = if ($sp.DisplayVersion) { ([string]$sp.DisplayVersion).Trim() } elseif ($sp.ReleaseId) { ([string]$sp.ReleaseId).Trim() } else { 'N/D' }
    $sBuild = if ($sp.CurrentBuild) { ([string]$sp.CurrentBuild).Trim() } elseif ($sp.CurrentBuildNumber) { ([string]$sp.CurrentBuildNumber).Trim() } else { 'N/D' }
    $sUbr = if ($null -ne $sp.UBR) { [string]$sp.UBR } else { '0' }
    $sDate = if ($sp.InstallDate) { Convert-UnixSeconds $sp.InstallDate } else { $null }
    $updateLabel = ''
    if ($sk.PSChildName -match '\((.+)\)') { $updateLabel = $Matches[1] }
    $sourceOsList.Add([PSCustomObject]@{ KeyName = $sk.PSChildName; UpdatedText = $updateLabel; DisplayVersion = $sDisplay; Build = ($sBuild + '.' + $sUbr); InstallDate = $sDate }) | Out-Null
}
$sourceOsList = @($sourceOsList | Sort-Object -Property InstallDate -Descending)

# CBS Enablement Packages
$cbsPackages = New-Object 'System.Collections.Generic.List[object]'
try {
    $pkgRoot = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Packages')
    if ($null -ne $pkgRoot) {
        $pattern = '(?i)(Enablement[-_]Package|(24H2|25H2|26H2)Enablement|Ge2[456]H2.*Enablement|KB5043080|KB5054156|KB5065789|KB5071417|KB5072033|KB5074109|KB5121794)'
        foreach ($n in $pkgRoot.GetSubKeyNames()) {
            if ($n -match $pattern) {
                $sub = $pkgRoot.OpenSubKey($n)
                if ($null -eq $sub) { continue }
                try {
                    $st = $sub.GetValue('CurrentState')
                    $it = Convert-FileTimeDwords -High $sub.GetValue('InstallTimeHigh') -Low $sub.GetValue('InstallTimeLow')
                    $tag = 'Enablement'
                    if ($n -match '(?i)(26H2|KB5121794)') { $tag = '26H2' }
                    elseif ($n -match '(?i)(25H2|KB5054156)') { $tag = '25H2' }
                    elseif ($n -match '(?i)(24H2)') { $tag = '24H2' }
                    $cbsPackages.Add([PSCustomObject]@{ Name = $n; Tag = $tag; StateCode = if ($null -ne $st) { [int]$st } else { -1 }; StateLabel = Get-CbsStateLabel $st; InstallTime = $it }) | Out-Null
                } finally { $sub.Close() }
            }
        }
        $pkgRoot.Close()
    }
} catch {}
$cbsPackages = @($cbsPackages | Sort-Object -Property InstallTime -Descending)

# Historico Windows Update
$wuEvents = New-Object 'System.Collections.Generic.List[object]'
try {
    $session = New-Object -ComObject Microsoft.Update.Session
    $searcher = $session.CreateUpdateSearcher()
    $totalHistory = [int]$searcher.GetTotalHistoryCount()
    if ($totalHistory -gt 0) {
        $take = if ($totalHistory -gt 300) { 300 } else { $totalHistory }
        foreach ($entry in $searcher.QueryHistory(0, $take)) {
            $title = [string]$entry.Title
            if ([string]::IsNullOrWhiteSpace($title)) { continue }
            if ($title -match '(?i)(26H2|25H2|24H2|KB5121794|KB5054156|enablement|habilita|feature\s+update|atualiza.{1,6}o\s+de\s+recurso|atualiza.{1,6}o\s+do\s+windows\s+11|windows\s+11.{0,24}vers)') {
                $localDate = $null
                try {
                    if ($entry.Date) {
                        $dt = [DateTime]$entry.Date
                        $localDate = if ($dt.Kind -eq [DateTimeKind]::Utc) { $dt.ToLocalTime() } else { [DateTime]::SpecifyKind($dt, [DateTimeKind]::Utc).ToLocalTime() }
                    }
                } catch {}
                $rc = [int]$entry.ResultCode
                $wuEvents.Add([PSCustomObject]@{ Date = $localDate; ResultCode = $rc; ResultLabel = Get-WuResultLabel $rc; Title = $title.Trim() }) | Out-Null
            }
        }
    }
} catch {}
$wuEvents = @($wuEvents | Sort-Object -Property Date -Descending)

# Artefatos e Politica WU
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
            $foundArtifacts.Add([PSCustomObject]@{ Label = $ap.Label; CreationTime = $item.CreationTime; LastWrite = $item.LastWriteTime }) | Out-Null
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
Write-ScanStep 'Analise forense (Source OS / CBS eKB / Windows Update / Disco)' $true

# Inventario de apps
$appsMap = @{}
foreach ($ur in @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x64' },
    @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x86' },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-User' }
)) {
    foreach ($it in @(Get-ItemProperty -Path $ur.Path -ErrorAction SilentlyContinue)) {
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
            $appsMap[$key] = [PSCustomObject]@{ Name = $name; Version = $ver; Publisher = $pub; Source = $ur.Source }
        }
    }
}

$appxAllowPattern = '(?i)(Windows365|RemoteDesktop|CompanyPortal|Teams|Citrix|VMware|Omnissa|Horizon|FortiClient|GlobalProtect|Zscaler|PulseSecure|AnyConnect|Cisco|TOTVS|SmartClient|Protheus|Fluig|Zoom|Slack|OneDrive|Chrome|Firefox|Brave|Adobe|CrowdStrike|SentinelOne|Netskope|Tanium|TeamViewer|AnyDesk|RustDesk|7-Zip|WinRAR|NotepadPlus|VSCode|VisualStudio|Docker|Postman|DBeaver|PgAdmin|Python|Git|Java|Yubico|YubiKey|VirtualBox|Cloudflare)'
$appxSkipPattern  = '(?i)(VCLibs|UI\.Xaml|NET\.Native|DirectX|WebView|HEIF|VP9|Webp|RawImage|DesktopAppInstaller|WindowsCalculator|WindowsCamera|WindowsAlarms|WindowsMaps|WindowsSoundRecorder|WindowsFeedbackHub|WindowsCommunicationsApps|MicrosoftSolitaireCollection|BingWeather|BingNews|BingSearch|Xbox|Zune|MixedReality|GetHelp|Getstarted|People|YourPhone|Todos|Paint|ScreenSketch|MicrosoftStickyNotes|WindowsNotepad|WindowsTerminal|SecHealthUI|StorePurchaseApp|WindowsStore|Clipchamp|QuickAssist|PowerAutomateDesktop|Wallet|OfficeHub|SkypeApp|SoundRecorder|LanguageExperiencePack|Speech|CrossDevice|DevHome)'
try {
    foreach ($ax in @(Get-AppxPackage -ErrorAction SilentlyContinue)) {
        if ($ax.IsFramework -or ([string]$ax.SignatureKind -eq 'System')) { continue }
        $axName = [string]$ax.Name
        if ([string]::IsNullOrWhiteSpace($axName)) { continue }
        $isAllowed = ($axName -match $appxAllowPattern)
        if (-not $isAllowed -and ($axName -match $appxSkipPattern)) { continue }
        if (-not $isAllowed -and ($axName -match '^(Microsoft\.|MicrosoftWindows\.)')) { continue }
        $key = ($axName.ToLowerInvariant() + '|appx')
        if (-not $appsMap.ContainsKey($key)) {
            $appsMap[$key] = [PSCustomObject]@{ Name = $axName; Version = [string]$ax.Version; Publisher = 'Microsoft Store / AppX'; Source = 'AppX' }
        }
    }
} catch {}
$installedApps = @($appsMap.Values | Sort-Object -Property Name)

# Inventario de inicializacao
$approvedHklmRun    = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$approvedHklmRun32  = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'
$approvedHklmFolder = Get-StartupApprovedMap 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
$approvedHkcuRun    = Get-StartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$approvedHkcuFolder = Get-StartupApprovedMap 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'

$startupItems = New-Object 'System.Collections.Generic.List[object]'
$skipProps = @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')
foreach ($loc in @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKLM Run'; Map = $approvedHklmRun },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'HKLM RunOnce'; Map = @{} },
    @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKLM Run32'; Map = $approvedHklmRun32 },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Scope = 'HKCU Run'; Map = $approvedHkcuRun },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'HKCU RunOnce'; Map = @{} }
)) {
    if (-not (Test-Path $loc.Path)) { continue }
    $props = Get-ItemProperty -Path $loc.Path -ErrorAction SilentlyContinue
    if ($null -eq $props) { continue }
    foreach ($p in $props.PSObject.Properties) {
        if ($skipProps -contains $p.Name) { continue }
        $lookup = $p.Name.ToLowerInvariant()
        $status = if ($loc.Map.ContainsKey($lookup)) { $loc.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{ Name = $p.Name; Status = $status; Scope = $loc.Scope; Command = ([string]$p.Value).Trim() }) | Out-Null
    }
}
foreach ($sf in @(
    @{ Path = [Environment]::GetFolderPath('Startup'); Scope = 'Pasta Usuario'; Map = $approvedHkcuFolder },
    @{ Path = [Environment]::GetFolderPath('CommonStartup'); Scope = 'Pasta Todos'; Map = $approvedHklmFolder }
)) {
    if ([string]::IsNullOrWhiteSpace($sf.Path) -or -not (Test-Path $sf.Path)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $sf.Path -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) {
        $lookup = $f.Name.ToLowerInvariant()
        $status = if ($sf.Map.ContainsKey($lookup)) { $sf.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{ Name = $f.Name; Status = $status; Scope = $sf.Scope; Command = $f.FullName }) | Out-Null
    }
}
$startupItems = @($startupItems | Sort-Object -Property Scope, Name)
Write-ScanStep ('Inventario (' + $installedApps.Count + ' apps e ' + $startupItems.Count + ' itens de inicializacao)') $true

# Indicadores Cloud / Normal
$cloudAppResults     = New-Object 'System.Collections.Generic.List[object]'
$cloudAppHits        = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $AppsExclusivosCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })
    $isFound = ($found.Count -gt 0)
    $detail = if ($isFound) { 'v' + $found[0].Version } else { 'nao instalado' }
    $cloudAppResults.Add([PSCustomObject]@{ Label = $pat; Found = $isFound; Detail = $detail }) | Out-Null
    if ($isFound) { $cloudAppHits.Add($found[0].Name) | Out-Null }
}
$normalAppHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $AppsExclusivosNormal) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    foreach ($f in @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })) { $normalAppHits.Add($f.Name) | Out-Null }
}
$cloudStartupResults = New-Object 'System.Collections.Generic.List[object]'
$cloudStartupHits    = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $StartupExclusivoCloud) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    $found = @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })
    $isFound = ($found.Count -gt 0)
    $detail = if ($isFound) { $found[0].Status + ' / ' + $found[0].Scope } else { 'nao encontrado' }
    $cloudStartupResults.Add([PSCustomObject]@{ Label = $pat; Found = $isFound; Detail = $detail }) | Out-Null
    if ($isFound) { $cloudStartupHits.Add($found[0].Name) | Out-Null }
}
$normalStartupHits = New-Object 'System.Collections.Generic.List[string]'
foreach ($pat in $StartupExclusivoNormal) {
    if ([string]::IsNullOrWhiteSpace($pat)) { continue }
    foreach ($f in @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })) { $normalStartupHits.Add($f.Name) | Out-Null }
}

$cloudHitsTotal   = $cloudAppHits.Count + $cloudStartupHits.Count
$cloudChecksTotal = [Math]::Max(1, $cloudAppResults.Count + $cloudStartupResults.Count)
$normalHitsTotal  = $normalAppHits.Count + $normalStartupHits.Count

# Sinais forenses 25H2 -> 26H2
$sourceWas25H2 = $false; $sourceWasOlder = $false; $sourceOlderVersion = ''; $source25H2Entry = $null
foreach ($so in $sourceOsList) {
    if ($so.DisplayVersion -eq '25H2' -or $so.Build -like '26200.*') {
        $sourceWas25H2 = $true
        if ($null -eq $source25H2Entry) { $source25H2Entry = $so }
    } elseif ($so.DisplayVersion -match '^(24H2|23H2|22H2|21H2)$') {
        $sourceWasOlder = $true
        if ([string]::IsNullOrWhiteSpace($sourceOlderVersion)) { $sourceOlderVersion = $so.DisplayVersion }
    }
}

$ekb26H2PostInstall = $false; $ekb26H2NearInstall = $false; $ekb26H2Entry = $null
foreach ($pkg in $cbsPackages) {
    if ($pkg.Tag -eq '26H2' -and ($pkg.StateCode -eq 112 -or $pkg.StateCode -eq 80)) {
        if ($null -eq $ekb26H2Entry) { $ekb26H2Entry = $pkg }
        if ($null -ne $pkg.InstallTime -and $null -ne $osInstallDate) {
            if (($pkg.InstallTime - $osInstallDate).TotalHours -gt 6) { $ekb26H2PostInstall = $true }
            else { $ekb26H2NearInstall = $true }
        } elseif ($null -ne $pkg.InstallTime) { $ekb26H2PostInstall = $true }
    }
}

$wu26H2Upgrade = $false; $wu26H2Entry = $null
foreach ($we in $wuEvents) {
    if ($we.Title -match '(?i)(26H2|KB5121794)' -and ($we.ResultCode -eq 2 -or $we.ResultCode -eq 3)) {
        if ($null -eq $wu26H2Entry) { $wu26H2Entry = $we }
        $wu26H2Upgrade = $true
    }
}

$policyPinned25H2  = ($policyTargetEnabled -and $policyTargetInfo -eq '25H2')
$hasWindowsOld      = ($null -ne ($foundArtifacts | Where-Object { $_.Label -eq 'C:\Windows.old' } | Select-Object -First 1))
$hasUpgradeEvidence = ($sourceWas25H2 -or $ekb26H2PostInstall -or $wu26H2Upgrade)
$upgradeSignalCount = ([int]$sourceWas25H2) + ([int]$ekb26H2PostInstall) + ([int]$wu26H2Upgrade) + ([int]$policyPinned25H2) + ([int]$hasWindowsOld)

$machineShortType = 'INCERTO'; $machineClass = 'INCERTO'; $verdictCode = 'INDETERMINADO'; $verdictTitle = ''; $verdictSummary = ''

if ($displayVersion -eq '25H2') {
    $verdictCode = 'CLOUD'; $machineClass = 'CLOUD'; $machineShortType = 'CLOUD (25H2)'
    $verdictTitle = 'MAQUINA CLOUD (Windows 11 25H2)'
    $verdictSummary = if ($cloudHitsTotal -gt 0) { 'Windows 11 25H2 + ' + $cloudHitsTotal + ' indicador(es) exclusivo(s) de Cloud confirmado(s).' } else { 'Windows 11 25H2 (perfil Cloud). Nenhum app extra (Yubico/VirtualBox) detectado.' }
} elseif ($displayVersion -eq '26H2') {
    if ($hasUpgradeEvidence -and $cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_ATUALIZADA'; $machineClass = 'CLOUD'; $machineShortType = 'CLOUD (25H2->26H2)'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Origem 25H2 via update CONFIRMADA + ' + $cloudHitsTotal + ' indicador(es) Cloud.'
    } elseif ($hasUpgradeEvidence) {
        $verdictCode = 'CLOUD_ATUALIZADA'; $machineClass = 'CLOUD'; $machineShortType = 'CLOUD (25H2->26H2)'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Evidencia concreta de origem 25H2 atualizada para 26H2 pelo update.'
    } elseif ($cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_PELOS_APPS'; $machineClass = 'CLOUD'; $machineShortType = 'CLOUD (apps)'
        $verdictTitle = 'MAQUINA CLOUD (26H2 COM APPS EXCLUSIVOS CLOUD)'
        $verdictSummary = 'Sem rastro de upgrade 25H2->26H2, mas com ' + $cloudHitsTotal + ' indicador(es) Cloud.'
    } elseif ($policyPinned25H2) {
        $verdictCode = 'CLOUD_PROVAVEL'; $machineClass = 'INCERTO'; $machineShortType = 'CONFERIR (GPO 25H2)'
        $verdictTitle = 'PROVAVEL MAQUINA CLOUD (26H2 COM POLITICA 25H2)'
        $verdictSummary = 'Politica TargetReleaseVersion fixada em 25H2. Confira o log completo.'
    } elseif ($sourceWasOlder) {
        $verdictCode = 'UPGRADE_ANTERIOR'; $machineClass = 'INCERTO'; $machineShortType = ('CONFERIR (de ' + $sourceOlderVersion + ')')
        $verdictTitle = ('26H2 ATUALIZADA DE ' + $sourceOlderVersion + ' (CONFERIR)')
        $verdictSummary = ('Source OS indica versao anterior ' + $sourceOlderVersion + '. Valide no log.')
    } else {
        $verdictCode = 'NORMAL'; $machineClass = 'NORMAL'; $machineShortType = 'NORMAL (26H2)'
        $verdictTitle = 'MAQUINA NORMAL (Windows 11 26H2 NATIVA)'
        $verdictSummary = 'Windows 11 26H2 nativo, sem vestigios de 25H2 e sem apps de Cloud.'
    }
} else {
    $verdictCode = 'INDETERMINADO'; $machineClass = 'INCERTO'; $machineShortType = ('OUTRA (' + $displayVersion + ')')
    $verdictTitle = ('CONFERIR MANUALMENTE (VERSAO ' + $displayVersion + ')')
    $verdictSummary = 'Versao diferente de 25H2 e 26H2. Pressione [L] para ver o log completo.'
}

if ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0) {
    $verdictSummary += ' ALERTA: itens de Cloud e Normal presentes!'
}
Write-ScanStep 'Classificacao forense concluida!' $true
Start-Sleep -Milliseconds 300

# ==============================================================================
# 2. COMPARACAO, RELATORIO (.TXT) E DASHBOARD
# ==============================================================================
function Compute-DeliveryCheck {
    param([object]$UserObj)

    $serialState = 'NAO_INFORMADO'
    if ($null -ne $UserObj -and -not [string]::IsNullOrWhiteSpace($UserObj.SeriePlanilha) -and $serial -ne 'N/D') {
        $serialState = if ($UserObj.SeriePlanilha.Trim().ToUpperInvariant() -eq $serial.ToUpperInvariant()) { 'OK' } else { 'DIVERGE' }
    }

    $exp = if ($null -ne $UserObj) { $UserObj.ExpectedType } else { 'NAO_INFORMADO' }
    $mixedApps = ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0)

    $status = 'CONSULTA'; $headline = ''; $subline1 = ''; $subline2 = ''
    $borderKey = 'Cyan'; $bgKey = 'BgCyan'; $fallback = [ConsoleColor]::Cyan
    $meterText = 'MODO CONSULTA'; $meterKey = 'Cyan'; $shouldBeep = $false

    if ($exp -eq 'NAO_INFORMADO') {
        if ($serialState -eq 'DIVERGE') {
            $status = 'DIVERGE'
            $headline = $script:G_FAIL + '  ATENCAO! NUMERO DE SERIE DIVERGENTE - MAQUINA ERRADA!'
            $subline1 = 'Planilha: ' + $UserObj.SeriePlanilha + '  |  BIOS atual: ' + $serial
            $subline2 = $script:G_PLAY + '  Confira se este notebook e o correto antes de continuar!'
            $borderKey = 'Red'; $bgKey = 'BgRed'; $fallback = [ConsoleColor]::Red
            $meterText = 'SERIAL DIVERGENTE'; $meterKey = 'Red'; $shouldBeep = $true
        } else {
            $status = 'CONSULTA'
            $headline = $(if ($verdictCode -eq 'NORMAL') { $script:G_OK } else { $script:G_DOT_F }) + '  ' + $verdictTitle
            $subline1 = $verdictSummary
            $subline2 = $script:G_PLAY + '  [U] comparar usuario  |  [Enter/I] instalar apps e checklist.'
            if ($verdictCode -eq 'NORMAL') {
                $borderKey = 'Green'; $bgKey = 'BgGreen'; $fallback = [ConsoleColor]::Green; $meterText = 'NORMAL (26H2)'; $meterKey = 'Green'
            } elseif ($verdictCode -eq 'CLOUD') {
                $borderKey = 'Cyan'; $bgKey = 'BgCyan'; $fallback = [ConsoleColor]::Cyan; $meterText = 'CLOUD (25H2)'; $meterKey = 'Cyan'
            } else {
                $borderKey = 'Yellow'; $bgKey = 'BgAmber'; $fallback = [ConsoleColor]::Yellow; $meterText = 'CLOUD / CONFERIR'; $meterKey = 'Yellow'
            }
        }
    } elseif ($serialState -eq 'DIVERGE' -and ($machineClass -in @('CLOUD','NORMAL')) -and ($machineClass -ne $exp)) {
        $status = 'DIVERGE'
        $headline = $script:G_FAIL + '  ERRO DUPLO! PERFIL E SERIAL DIVERGEM - NAO ENTREGAR!'
        $subline1 = 'Esperado: ' + $exp + ' (' + $UserObj.SeriePlanilha + ')  |  Maq: ' + $machineShortType + ' (' + $serial + ')'
        $subline2 = $script:G_PLAY + '  PARE! Pegue a maquina correta (' + $exp + ') e confira o serial!'
        $borderKey = 'Red'; $bgKey = 'BgRed'; $fallback = [ConsoleColor]::Red
        $meterText = 'PERFIL + SERIAL ERRADOS'; $meterKey = 'Red'; $shouldBeep = $true
    } elseif ($machineClass -in @('CLOUD','NORMAL') -and $machineClass -ne $exp) {
        $status = 'DIVERGE'
        $headline = $script:G_FAIL + '  ATENCAO! DIVERGENCIA DETECTADA - NAO ENTREGAR!'
        $subline1 = 'Esperado (Usuario): ' + $exp + '   |   Detectado (Maquina): ' + $machineShortType
        $subline2 = if ($exp -eq 'NORMAL') { $script:G_PLAY + '  Troque por uma maquina NORMAL (Windows 11 Pro 26H2 nativa)!' } else { $script:G_PLAY + '  Troque por uma maquina CLOUD (25H2 / Yubico / VirtualBox)!' }
        $borderKey = 'Red'; $bgKey = 'BgRed'; $fallback = [ConsoleColor]::Red
        $meterText = 'DIVERGE (' + $machineClass + ' != ' + $exp + ')'; $meterKey = 'Red'; $shouldBeep = $true
    } elseif ($serialState -eq 'DIVERGE') {
        $status = 'DIVERGE'
        $headline = $script:G_FAIL + '  ATENCAO! SERIAL DIVERGENTE - MAQUINA ERRADA!'
        $subline1 = 'Perfil bate (' + $exp + '), MAS serial nao confere com a planilha!'
        $subline2 = $script:G_PLAY + '  Planilha: ' + $UserObj.SeriePlanilha + '  |  BIOS: ' + $serial
        $borderKey = 'Red'; $bgKey = 'BgRed'; $fallback = [ConsoleColor]::Red
        $meterText = 'SERIAL DIVERGENTE'; $meterKey = 'Red'; $shouldBeep = $true
    } elseif ($machineClass -eq 'INCERTO' -or $mixedApps) {
        $status = 'ATENCAO'
        $headline = '!  ATENCAO! REVISAO MANUAL NECESSARIA ANTES DE ENTREGAR!'
        $subline1 = 'Esperado: ' + $exp + '   |   Maquina: ' + $machineShortType
        $subline2 = $script:G_PLAY + '  ' + (Cut-Text $verdictSummary 64)
        $borderKey = 'Yellow'; $bgKey = 'BgAmber'; $fallback = [ConsoleColor]::Yellow
        $meterText = 'REVISAO MANUAL'; $meterKey = 'Yellow'; $shouldBeep = $true
    } else {
        $status = 'LIBERADO'
        $headline = $script:G_OK + '  LIBERADO - MAQUINA E USUARIO CONFEREM!'
        $subline1 = 'Maquina ' + $machineShortType + '  =  Usuario ' + $exp + ($(if ($serialState -eq 'OK') { '  |  Serial OK' } else { '' }))
        $subline2 = if ($verdictCode -eq 'CLOUD_ATUALIZADA') { $script:G_PLAY + '  Nota: era 25H2 e atualizou p/ 26H2 pelo update (imagem Cloud OK).' } else { $script:G_PLAY + '  Pressione [Enter/I] para instalar os apps e abrir o checklist.' }
        $borderKey = 'Green'; $bgKey = 'BgGreen'; $fallback = [ConsoleColor]::Green
        $meterText = 'COMPATIVEIS (' + $machineClass + ' = ' + $exp + ')'; $meterKey = 'Green'
    }

    return [PSCustomObject]@{
        Status = $status; Headline = $headline; Subline1 = $subline1; Subline2 = $subline2
        BorderKey = $borderKey; BgKey = $bgKey; Fallback = $fallback; SerialState = $serialState
        MeterText = $meterText; MeterKey = $meterKey; ShouldBeep = $shouldBeep
    }
}

function Build-ReportLines {
    param([object]$UserObj, [object]$CheckObj)
    $script:ReportLines.Clear()
    Add-ReportLine '========================================================================'
    Add-ReportLine '   BATFASTDB4 - RELATORIO COMPLETO (VERIFICACAO + INSTALACAO + FIELD)'
    Add-ReportLine '========================================================================'
    Add-ReportLine ''
    Add-ReportLine '+----------------------------------------------------------------------+'
    Add-ReportLine ('|  ENTREGA  : ' + $CheckObj.Status)
    Add-ReportLine ('|  RESUMO   : ' + ($CheckObj.Headline -replace '^\S+\s+', ''))
    Add-ReportLine ('|  MAQUINA  : ' + $verdictTitle)
    Add-ReportLine ('|  CODIGO   : ' + $verdictCode)
    Add-ReportLine '+----------------------------------------------------------------------+'
    Add-ReportLine ('  ' + $CheckObj.Subline1)
    Add-ReportLine ('  ' + ($CheckObj.Subline2 -replace '^\S+\s+', ''))
    if (-not [string]::IsNullOrWhiteSpace($script:DivergenceOverrideNote)) {
        Add-ReportLine ('  *** ' + $script:DivergenceOverrideNote)
    }

    if ($null -ne $UserObj -and $UserObj.Source -ne 'Consulta') {
        Add-ReportSection '0. COMPARACAO COM USUARIO INFORMADO'
        Add-ReportKV 'Origem da informacao' $UserObj.Source
        Add-ReportKV 'Perfil esperado' $UserObj.ExpectedType
        Add-ReportKV 'Nome' $UserObj.Nome
        Add-ReportKV 'E-mail' $UserObj.Email
        Add-ReportKV 'Coluna Padrao' $UserObj.Padrao
        Add-ReportKV 'Modelo / Patrimonio' ($UserObj.Modelo + ' / ' + $UserObj.Patrimonio)
        Add-ReportKV 'Serial na planilha' ($(if ($UserObj.SeriePlanilha) { $UserObj.SeriePlanilha } else { 'N/D' }))
        Add-ReportKV 'Serial BIOS x Planilha' $CheckObj.SerialState
        if ($UserObj.BeyondTrust)  { Add-ReportKV 'BeyondTrust (planilha)'   $UserObj.BeyondTrust }
        if ($UserObj.PacoteOffice) { Add-ReportKV 'Pacote Office (planilha)' $UserObj.PacoteOffice }
        if ($UserObj.WebAgent)     { Add-ReportKV 'WebAgent (planilha)'      $UserObj.WebAgent }
        if ($UserObj.FieldResp)    { Add-ReportKV 'Field responsavel'        $UserObj.FieldResp }
    }

    if ($script:InstallResults.Count -gt 0) {
        Add-ReportSection '0A. RESULTADO DAS INSTALACOES AUTOMATIZADAS'
        foreach ($ir in $script:InstallResults) {
            Add-ReportLine ('  [' + $ir.Status.PadRight(10) + '] ' + $ir.Task.PadRight(24) + ' | ' + $ir.Detail)
        }
    }

    if ($script:ChecklistResults.Count -gt 0) {
        Add-ReportSection '0B. CHECKLIST HUMANO (FIELD)'
        foreach ($ci in $script:ChecklistResults) {
            $tag = if ($ci.Checked) { '[OK]      ' } else { '[PENDENTE]' }
            Add-ReportLine ('  ' + $tag + ' ' + $ci.Title + '  (' + $ci.OpenedText + ')')
        }
    }

    Add-ReportSection '1. IDENTIFICACAO DA MAQUINA E SISTEMA'
    Add-ReportKV 'Data da verificacao' (Format-DateBR (Get-Date))
    Add-ReportKV 'Hostname' $hostname
    Add-ReportKV 'Numero de serie (BIOS)' $serial
    Add-ReportKV 'Fabricante / Modelo' ($manufacturer + ' / ' + $model)
    Add-ReportKV 'Usuario / Vinculo' ($userName + ' / ' + $joinStatus)
    Add-ReportKV 'Executando como Admin' ($(if ($isAdmin) { 'Sim' } else { 'Nao' }))
    Add-ReportKV 'Sistema operacional' $osPrettyName
    Add-ReportKV 'Edicao' $editionId
    Add-ReportKV 'Versao (DisplayVersion)' $displayVersion
    Add-ReportKV 'Build completa' $fullBuild
    Add-ReportKV 'BuildLabEx' $buildLabEx
    Add-ReportKV 'Data de instalacao SO' (Format-DateBR $osInstallDate)
    Add-ReportKV 'Politica versao alvo' ($(if ($policyTargetEnabled) { $policyTargetInfo + ' (ativa)' } else { $policyTargetInfo }))

    Add-ReportSection '2. INDICADORES EXCLUSIVOS CLOUD (MAPEAMENTO REAL)'
    foreach ($r in $cloudAppResults)     { Add-ReportLine ('  ' + ($(if ($r.Found) { '[SIM]' } else { '[NAO]' })) + ' [App]     ' + $r.Label.PadRight(36) + ' | ' + $r.Detail) }
    foreach ($r in $cloudStartupResults) { Add-ReportLine ('  ' + ($(if ($r.Found) { '[SIM]' } else { '[NAO]' })) + ' [Startup] ' + $r.Label.PadRight(36) + ' | ' + $r.Detail) }

    Add-ReportSection '3. ANALISE DE ORIGEM (25H2 ATUALIZADA PARA 26H2?)'
    Add-ReportKV 'Source OS era 25H2' ($(if ($sourceWas25H2) { 'SIM - ' + (Format-DateBR $source25H2Entry.InstallDate) } else { 'NAO' }))
    Add-ReportKV 'eKB 26H2 pos-instalacao' ($(if ($ekb26H2PostInstall) { 'SIM - ' + (Format-DateBR $ekb26H2Entry.InstallTime) } elseif ($ekb26H2NearInstall) { 'NAO (pre-integrado na ISO)' } else { 'NAO' }))
    Add-ReportKV 'Windows Update -> 26H2' ($(if ($wu26H2Upgrade) { 'SIM - ' + (Format-DateBR $wu26H2Entry.Date) + ' (' + $wu26H2Entry.ResultLabel + ')' } else { 'NAO' }))
    Add-ReportKV 'Politica fixada em 25H2' ($(if ($policyPinned25H2) { 'SIM - TargetReleaseVersionInfo = 25H2' } else { 'NAO' }))
    Add-ReportKV 'Pasta C:\Windows.old' ($(if ($hasWindowsOld) { 'SIM - Pasta presente' } else { 'NAO' }))

    if ($sourceOsList.Count -gt 0) {
        Add-ReportLine ''
        Add-ReportLine '  Historico Source OS no Registro:'
        foreach ($so in $sourceOsList) {
            Add-ReportLine ('    - ' + $so.DisplayVersion.PadRight(6) + ' | Build ' + $so.Build.PadRight(12) + ' | Instalado: ' + (Format-DateBR $so.InstallDate) + ($(if ($so.UpdatedText) { ' | ' + $so.UpdatedText } else { '' })))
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

    Add-ReportSection ('4. APLICATIVOS DE INICIALIZACAO (' + $startupItems.Count + ' itens)')
    foreach ($si in $startupItems) {
        Add-ReportLine ('  [' + $si.Status.PadRight(10) + '] ' + $si.Scope.PadRight(13) + ' | ' + $si.Name)
        if (-not [string]::IsNullOrWhiteSpace($si.Command)) {
            Add-ReportLine ('                 -> ' + (Cut-Text $si.Command 120))
        }
    }

    Add-ReportSection ('5. PROGRAMAS INSTALADOS (' + $installedApps.Count + ' itens)')
    foreach ($app in $installedApps) {
        $verText = if ([string]::IsNullOrWhiteSpace($app.Version)) { '-' } else { $app.Version }
        Add-ReportLine ('  - ' + $app.Name + '  |  v' + $verText + '  |  ' + $app.Source)
    }

    if ($script:InstallLogLines.Count -gt 0) {
        Add-ReportSection '6. LOG DETALHADO DAS INSTALACOES'
        foreach ($il in $script:InstallLogLines) { Add-ReportLine ('  ' + $il) }
    }

    Add-ReportLine ''
    Add-ReportLine '========================================================================'
    Add-ReportLine '  FIM DO RELATORIO - BATFASTDB4'
    Add-ReportLine '========================================================================'
}

function Show-ReportViewer {
    param([object]$CheckObj)
    try { Clear-Host } catch {}
    foreach ($ln in $script:ReportLines) {
        if ($ln -match '^\|\s*(VEREDITO|ENTREGA|RESUMO)') { Write-Host $ln -ForegroundColor $CheckObj.Fallback }
        elseif ($ln -match '^===') { Write-Host $ln -ForegroundColor DarkGray }
        elseif ($ln -match '^\s+[0-6][AB]?\.\s+') { Write-Host $ln -ForegroundColor White }
        elseif ($ln -match '^\s+\*\*\*') { Write-Host $ln -ForegroundColor Yellow }
        elseif ($ln -match '^\s+\[(OK|REBOOT|ATIVO)') { Write-Host $ln -ForegroundColor Green }
        elseif ($ln -match '^\s+\[(PENDENTE|DESATIVADO|AVISO)') { Write-Host $ln -ForegroundColor DarkYellow }
        elseif ($ln -match '^\s+\[FALHA') { Write-Host $ln -ForegroundColor Red }
        elseif ($ln -match '^\s+\[SIM\]') { Write-Host $ln -ForegroundColor Cyan }
        else { Write-Host $ln -ForegroundColor Gray }
    }
    Write-Host ''
    [void](Read-Host '  Pressione Enter para voltar')
}

function Save-ReportTxt {
    try {
        $desktop = [Environment]::GetFolderPath('Desktop')
        if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) { $desktop = Join-Path $env:USERPROFILE 'Desktop' }
        if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop)) { $desktop = $env:TEMP }
        $safeHost = ($hostname -replace '[^a-zA-Z0-9_-]', '_')
        $safeSerial = ($serial -replace '[^a-zA-Z0-9_-]', '_')
        $outPath = Join-Path $desktop ('Relatorio_' + $safeHost + '_' + $safeSerial + '_' + (Get-Date).ToString('yyyyMMdd_HHmmss') + '.txt')
        [IO.File]::WriteAllLines($outPath, $script:ReportLines.ToArray(), [Text.UTF8Encoding]::new($true))
        return ($script:G_OK + ' Salvo em: ' + (Cut-Text $outPath 56))
    } catch {
        return '! Nao foi possivel salvar o arquivo .txt.'
    }
}

function Show-Dashboard {
    param([object]$UserObj, [object]$CheckObj, [string]$StatusMessage = '')
    try { Clear-Host } catch {}
    Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  ' + $script:G_MID + '  Refresh Verifier  ' + $script:G_MID + '  Cloud (25H2) vs Normal (26H2)') -FallbackColor Cyan -Bold
    Write-Host ''

    $boxTitle = switch ($CheckObj.Status) {
        'LIBERADO' { 'VEREDITO DE ENTREGA - OK' }
        'DIVERGE'  { 'ALERTA CRITICO DE ENTREGA' }
        'ATENCAO'  { 'REVISAO MANUAL NECESSARIA' }
        default    { 'RESULTADO DA VERIFICACAO' }
    }
    Write-VtOrColor (Get-BoxTop $boxTitle 74 $CheckObj.BorderKey $CheckObj.BorderKey) $CheckObj.Fallback
    Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi (Cut-Text $CheckObj.Headline 68) $CheckObj.BorderKey -Bold)) 74 $CheckObj.BorderKey $CheckObj.BgKey) $CheckObj.Fallback
    Write-VtOrColor (Get-BoxLine ('     ' + (ConvertTo-Ansi (Cut-Text $CheckObj.Subline1 65) 'White')) 74 $CheckObj.BorderKey $CheckObj.BgKey) $CheckObj.Fallback
    Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi (Cut-Text $CheckObj.Subline2 68) 'Text')) 74 $CheckObj.BorderKey $CheckObj.BgKey) $CheckObj.Fallback
    Write-VtOrColor (Get-BoxBot 74 $CheckObj.BorderKey) $CheckObj.Fallback
    Write-Host ''

    $mColor = switch ($machineClass) { 'CLOUD' { 'Cyan' } 'NORMAL' { 'Green' } default { 'Yellow' } }
    $uColor = switch ($UserObj.ExpectedType) { 'CLOUD' { 'Cyan' } 'NORMAL' { 'Green' } default { 'Muted' } }

    $leftRows = @(
        (' Tipo    : ' + (ConvertTo-Ansi (Cut-Text $machineShortType 22) $mColor -Bold)),
        (' Windows : ' + (ConvertTo-Ansi (Cut-Text ($osPrettyName + ' ' + $displayVersion) 22) 'White')),
        (' Build   : ' + (ConvertTo-Ansi (Cut-Text $fullBuild 22) 'Muted')),
        (' Serial  : ' + (ConvertTo-Ansi (Cut-Text $serial 22) 'White'))
    )

    if ($UserObj.ExpectedType -eq 'NAO_INFORMADO' -and $CheckObj.SerialState -eq 'NAO_INFORMADO') {
        $rightRows = @(
            (' Tipo    : ' + (ConvertTo-Ansi 'Nao informado' 'Muted')),
            (' Nome    : ' + (ConvertTo-Ansi 'Modo consulta' 'Muted')),
            (' Dica    : ' + (ConvertTo-Ansi 'Ctrl+C na planilha' 'Cyan')),
            (' Atalho  : ' + (ConvertTo-Ansi 'Pressione [U] abaixo' 'Muted'))
        )
        $rBorder = 'Border'
    } else {
        $serBadge = switch ($CheckObj.SerialState) {
            'OK'      { ConvertTo-Ansi ('[' + $script:G_OK + ' OK]') 'Green' -Bold }
            'DIVERGE' { ConvertTo-Ansi ('[' + $script:G_FAIL + ' ERR]') 'Red' -Bold }
            default   { '' }
        }
        $serVal = if (-not [string]::IsNullOrWhiteSpace($UserObj.SeriePlanilha)) { $UserObj.SeriePlanilha } else { 'nao informado' }
        $serMax = if ($serBadge) { 14 } else { 22 }
        $uTypeLabel = if ($UserObj.ExpectedType -eq 'NAO_INFORMADO') { 'NAO DEFINIDO' } else { $UserObj.ExpectedType + ' (' + $UserObj.Source + ')' }
        $rightRows = @(
            (' Tipo    : ' + (ConvertTo-Ansi (Cut-Text $uTypeLabel 22) $uColor -Bold)),
            (' Nome    : ' + (ConvertTo-Ansi (Cut-Text $UserObj.Nome 22) 'White')),
            (' Padrao  : ' + (ConvertTo-Ansi (Cut-Text $UserObj.Padrao 22) 'Muted')),
            (' Serial  : ' + (ConvertTo-Ansi (Cut-Text $serVal $serMax) 'White') + ($(if ($serBadge) { ' ' + $serBadge } else { '' })))
        )
        $rBorder = if ($CheckObj.Status -eq 'DIVERGE') { 'Red' } elseif ($CheckObj.Status -eq 'LIBERADO') { 'Green' } else { 'Border' }
    }

    Write-VtOrColor ((Get-BoxTop 'Maquina detectada' 36 $mColor $mColor) + '  ' + (Get-BoxTop 'Usuario informado' 36 $rBorder $rBorder)) Cyan
    for ($i = 0; $i -lt 4; $i++) {
        Write-VtOrColor ((Get-BoxLine $leftRows[$i] 36 $mColor) + '  ' + (Get-BoxLine $rightRows[$i] 36 $rBorder)) Gray
    }
    Write-VtOrColor ((Get-BoxBot 36 $mColor) + '  ' + (Get-BoxBot 36 $rBorder)) DarkGray
    Write-Host ''

    Write-VtOrColor (Get-BoxTop 'Diagnostico visual' 74 'Border' 'White') Cyan
    $cloudBar = Get-MeterBar -Current $cloudHitsTotal -Max $cloudChecksTotal -BarLen 16 -FillKey 'Cyan'
    $cloudNote = if ($cloudHitsTotal -gt 0) { ConvertTo-Ansi ($script:G_OK + ' apps/startup Cloud') 'Cyan' } else { ConvertTo-Ansi ($script:G_DOT_E + ' nenhum detectado') 'Muted' }
    Write-VtOrColor (Get-BoxLine ('  Indicadores Cloud   [' + $cloudBar + '] ' + $cloudHitsTotal + '/' + $cloudChecksTotal + '  ' + $cloudNote) 74) Gray

    $upgBar = Get-MeterBar -Current $upgradeSignalCount -Max 5 -BarLen 16 -FillKey 'Yellow'
    $upgNote = if ($hasUpgradeEvidence) { ConvertTo-Ansi ($script:G_DOT_F + ' rastro 25H2->26H2') 'Yellow' } elseif ($upgradeSignalCount -gt 0) { ConvertTo-Ansi ($script:G_DOT_F + ' indicio parcial') 'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' sem rastro update') 'Muted' }
    Write-VtOrColor (Get-BoxLine ('  Upgrade 25H2->26H2  [' + $upgBar + '] ' + $upgradeSignalCount + '/5  ' + $upgNote) 74) Gray

    $compatGlyph = switch ($CheckObj.Status) {
        'LIBERADO' { ConvertTo-Ansi ($script:G_FULL * 16) 'Green' }
        'DIVERGE'  { ConvertTo-Ansi ($script:G_FAIL * 16) 'Red' }
        'ATENCAO'  { ConvertTo-Ansi (($script:G_FULL * 8) + ($script:G_LIGHT * 8)) 'Yellow' }
        default    { ConvertTo-Ansi ($script:G_FULL * 16) $CheckObj.MeterKey }
    }
    Write-VtOrColor (Get-BoxLine ('  Entrega (Maq x Usr) [' + $compatGlyph + '] ' + (ConvertTo-Ansi (Cut-Text $CheckObj.MeterText 26) $CheckObj.MeterKey -Bold)) 74) Gray
    Write-VtOrColor (Get-BoxBot 74) DarkGray
    Write-Host ''

    $evCloudParts = @()
    foreach ($r in $cloudAppResults) {
        $short = switch -Wildcard ($r.Label) {
            '*Authenticator*' { 'Yubico Auth' }
            '*Manager CLI*'   { 'YubiKey CLI' }
            '*VirtualBox*'    { 'VirtualBox' }
            default           { Cut-Text $r.Label 12 }
        }
        $sym = if ($r.Found) { ConvertTo-Ansi $script:G_OK 'Cyan' } else { ConvertTo-Ansi $script:G_DOT_E 'Muted' }
        $txt = if ($r.Found) { ConvertTo-Ansi $short 'Text' } else { ConvertTo-Ansi $short 'Muted' }
        $evCloudParts += ($sym + ' ' + $txt)
    }
    foreach ($r in $cloudStartupResults) {
        $sym = if ($r.Found) { ConvertTo-Ansi $script:G_OK 'Cyan' } else { ConvertTo-Ansi $script:G_DOT_E 'Muted' }
        $txt = if ($r.Found) { ConvertTo-Ansi (Cut-Text $r.Label 12) 'Text' } else { ConvertTo-Ansi (Cut-Text $r.Label 12) 'Muted' }
        $evCloudParts += ($sym + ' ' + $txt)
    }
    $evUpgParts = @(
        $(if ($sourceWas25H2)      { ConvertTo-Ansi ($script:G_DOT_F + ' SourceOS') 'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' SourceOS') 'Muted' }),
        $(if ($ekb26H2PostInstall) { ConvertTo-Ansi ($script:G_DOT_F + ' eKB 26H2') 'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' eKB 26H2') 'Muted' }),
        $(if ($wu26H2Upgrade)      { ConvertTo-Ansi ($script:G_DOT_F + ' WU->26H2') 'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' WU->26H2') 'Muted' }),
        $(if ($policyPinned25H2)   { ConvertTo-Ansi ($script:G_DOT_F + ' GPO 25H2') 'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' GPO 25H2') 'Muted' }),
        $(if ($hasWindowsOld)      { ConvertTo-Ansi ($script:G_DOT_F + ' Win.old')  'Yellow' } else { ConvertTo-Ansi ($script:G_DOT_E + ' Win.old')  'Muted' })
    )

    Write-VtOrColor (Get-BoxTop 'Evidencias detectadas' 74 'Border' 'White') Cyan
    Write-VtOrColor (Get-BoxLine ('  Cloud : ' + ($evCloudParts -join '  ')) 74) Gray
    Write-VtOrColor (Get-BoxLine ('  25->26: ' + ($evUpgParts -join '  ')) 74) Gray
    $meta = '  Host: ' + (Cut-Text $hostname 18) + ' ' + $script:G_MID + ' ' + $installedApps.Count + ' apps ' + $script:G_MID + ' ' + $startupItems.Count + ' startup ' + $script:G_MID + ' Admin'
    Write-VtOrColor (Get-BoxLine (ConvertTo-Ansi $meta 'Muted') 74) DarkGray
    Write-VtOrColor (Get-BoxBot 74) DarkGray

    if (-not [string]::IsNullOrWhiteSpace($StatusMessage)) {
        Write-VtOrColor ('  ' + (ConvertTo-Ansi $StatusMessage 'Green')) Green
    } else { Write-Host '' }

    $footer = '  ' +
        (ConvertTo-Ansi '[Enter/I]' 'Green' -Bold) + ' Instalar  ' +
        (ConvertTo-Ansi '[C]' 'Cyan' -Bold) + ' Checklist  ' +
        (ConvertTo-Ansi '[L]' 'Cyan' -Bold) + ' Log  ' +
        (ConvertTo-Ansi '[S]' 'Cyan' -Bold) + ' .txt  ' +
        (ConvertTo-Ansi '[U]' 'Cyan' -Bold) + ' Usr  ' +
        (ConvertTo-Ansi '[Q]' 'Muted' -Bold) + ' Sair'
    Write-VtOrColor $footer White
}

# ==============================================================================
# 3. TRAVA DE DIVERGENCIA + CHECKLIST HUMANO (FIELD)
# ==============================================================================
function Get-DivergenceDetails {
    param([object]$UserObj, [object]$CheckObj)
    $reasons = New-Object 'System.Collections.Generic.List[string]'
    $exp = if ($null -ne $UserObj) { $UserObj.ExpectedType } else { 'NAO_INFORMADO' }
    $mixedApps = ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0)
    if ($exp -in @('CLOUD', 'NORMAL') -and $machineClass -in @('CLOUD', 'NORMAL') -and $machineClass -ne $exp) {
        $reasons.Add('Perfil divergente: usuario espera ' + $exp + ', mas a maquina e ' + $machineShortType + '.') | Out-Null
    }
    if ($CheckObj.SerialState -eq 'DIVERGE') {
        $reasons.Add('Serial divergente: planilha informa "' + $UserObj.SeriePlanilha + '", mas a BIOS e "' + $serial + '".') | Out-Null
    }
    if ($mixedApps) {
        $reasons.Add('Indicadores misturados: foram encontrados itens de Cloud e Normal juntos.') | Out-Null
    }
    if ($CheckObj.Status -eq 'ATENCAO' -and $machineClass -eq 'INCERTO') {
        $reasons.Add('Classificacao incerta (' + $machineShortType + '): ' + $verdictSummary) | Out-Null
    }
    if ($reasons.Count -eq 0) { $reasons.Add($CheckObj.Subline1) | Out-Null }
    return @($reasons)
}

function Confirm-DivergenceIfNeeded {
    param([object]$UserObj, [object]$CheckObj)
    $script:DivergenceOverrideNote = ''
    if ($CheckObj.Status -notin @('DIVERGE', 'ATENCAO')) { return 'CONTINUE' }

    if ($CheckObj.ShouldBeep) {
        try { [Console]::Beep(620, 180); [Console]::Beep(420, 220) } catch {}
    }

    $reasons   = @(Get-DivergenceDetails -UserObj $UserObj -CheckObj $CheckObj)
    $boxBorder = if ($CheckObj.Status -eq 'DIVERGE') { 'Red' } else { 'Yellow' }
    $boxBg     = if ($CheckObj.Status -eq 'DIVERGE') { 'BgRed' } else { 'BgAmber' }
    $boxFall   = if ($CheckObj.Status -eq 'DIVERGE') { [ConsoleColor]::Red } else { [ConsoleColor]::Yellow }
    $boxTitle  = if ($CheckObj.Status -eq 'DIVERGE') { 'AVISO DE DIVERGENCIA DETECTADA' } else { 'AVISO - REVISAO NECESSARIA' }

    while ($true) {
        try { Clear-Host } catch {}
        Write-Host ''
        Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  ' + $script:G_MID + '  Alerta antes de prosseguir') -FallbackColor Cyan -Bold
        Write-Host ''
        Write-VtOrColor (Get-BoxTop $boxTitle 74 $boxBorder $boxBorder) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi (Cut-Text $CheckObj.Headline 68) $boxBorder -Bold)) 74 $boxBorder $boxBg) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi ('Hostname: ' + $hostname + '  |  BIOS Serial: ' + $serial) 'White')) 74 $boxBorder $boxBg) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi ('Maquina : ' + $machineShortType + '  |  Win ' + $displayVersion + ' (' + $fullBuild + ')') 'Text')) 74 $boxBorder $boxBg) $boxFall
        if ($null -ne $UserObj -and $UserObj.Source -ne 'Consulta') {
            Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi ('Usuario : ' + (Cut-Text $UserObj.Nome 26) + '  |  Esperado: ' + $UserObj.ExpectedType) 'Text')) 74 $boxBorder $boxBg) $boxFall
        }
        Write-VtOrColor (Get-BoxBot 74 $boxBorder) $boxFall
        Write-Host ''

        Write-VtOrColor (Get-BoxTop 'Detalhes encontrados' 74 'Border' 'White') Cyan
        foreach ($r in $reasons) {
            Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi $script:G_FAIL $boxBorder -Bold) + ' ' + (ConvertTo-Ansi (Cut-Text $r 66) 'White')) 74) Gray
            if ($r.Length -gt 66) {
                Write-VtOrColor (Get-BoxLine ('    ' + (ConvertTo-Ansi (Cut-Text ($r.Substring(66).Trim()) 66) 'Muted')) 74) Gray
            }
        }
        Write-VtOrColor (Get-BoxBot 74) DarkGray
        Write-Host ''

        $q1 = (Read-Host '  Continuar mesmo assim? [S] Sim  /  [N] Nao  /  [L] Log  /  [U] Trocar usr').Trim()
        if ($q1 -match '^(?i)(l|log|ver)$') { Show-ReportViewer -CheckObj $CheckObj; continue }
        if ($q1 -match '^(?i)(u|usr|usuario|trocar)$') { return 'CHANGE_USER' }
        if ($q1 -match '^(?i)(s|sim|y|yes)$') {
            Write-Host ''
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'CONFIRMACAO OBRIGATORIA:' $boxBorder -Bold) + ' ' + (ConvertTo-Ansi 'Voce assumira o risco de prosseguir com divergencia.' 'Text')) $boxFall
            $q2 = (Read-Host '  Digite CONFIRMAR para prosseguir (ou Enter para cancelar)').Trim()
            if ($q2.ToUpperInvariant() -eq 'CONFIRMAR') {
                $script:DivergenceOverrideNote = 'DIVERGENCIA/ALERTA CONFIRMADO MANUALMENTE pelo Field em ' + (Format-DateBR (Get-Date))
                Build-ReportLines -UserObj $UserObj -CheckObj $CheckObj
                return 'CONTINUE'
            }
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Confirmacao cancelada.' 'Yellow')) Yellow
            Start-Sleep -Milliseconds 800
            continue
        }
        Write-Host ''
        $qAbort = (Read-Host '  [U] Trocar usuario   [L] Ver log   [S] Salvar .txt   [Enter] Encerrar').Trim()
        if ($qAbort -match '^(?i)(u|usr|usuario|trocar)$') { return 'CHANGE_USER' }
        elseif ($qAbort -match '^(?i)(l|log|ver)$') { Show-ReportViewer -CheckObj $CheckObj; continue }
        elseif ($qAbort -match '^(?i)(s|sim|salvar)$') {
            Write-VtOrColor ('  ' + (ConvertTo-Ansi (Save-ReportTxt) 'Green')) Green
            Start-Sleep -Milliseconds 1400
            return 'ABORT'
        } else { return 'ABORT' }
    }
}

function Resolve-FirstExistingPath {
    param([string[]]$Candidates)
    foreach ($p in $Candidates) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p)) {
            return $p
        }
    }
    return ''
}

function Get-AppVerifyTargets {
    param([string]$TaskName)
    $pf64 = $env:ProgramFiles
    $pf86 = ${env:ProgramFiles(x86)}
    $dlBt = Join-Path (Join-Path $env:USERPROFILE 'Downloads') 'Agente Beyond 0909'

    if ($TaskName -match '(?i)beyond') {
        $loc = Resolve-FirstExistingPath @(
            (Join-Path $pf64 'Avecto\Privilege Guard Client\PGHook.dll'),
            (Join-Path $pf64 'Avecto\Privilege Guard Client'),
            (Join-Path $pf86 'Avecto\Privilege Guard Client'),
            (Join-Path $pf64 'BeyondTrust'),
            (Join-Path $pf86 'BeyondTrust'),
            $dlBt
        )
        return [PSCustomObject]@{ LocalPath = $loc; AppsTarget = 'ms-settings:appsfeatures'; AppsLabel = 'Apps'; LocalHint = 'Pasta BeyondTrust / Avecto' }
    }
    if ($TaskName -match '(?i)office') {
        $loc = Resolve-FirstExistingPath @(
            (Join-Path $pf64 'Microsoft Office\Office15\WINWORD.EXE'),
            (Join-Path $pf86 'Microsoft Office\Office15\WINWORD.EXE'),
            (Join-Path $pf64 'Microsoft Office\Office15'),
            (Join-Path $pf86 'Microsoft Office\Office15'),
            (Join-Path $pf64 'Microsoft Office\root\Office16\WINWORD.EXE'),
            (Join-Path $pf86 'Microsoft Office\root\Office16\WINWORD.EXE')
        )
        return [PSCustomObject]@{ LocalPath = $loc; AppsTarget = 'ms-settings:appsfeatures'; AppsLabel = 'Apps'; LocalHint = 'Pasta Office 2013' }
    }
    if ($TaskName -match '(?i)visio') {
        $loc = Resolve-FirstExistingPath @(
            (Join-Path $pf64 'Microsoft Office\Office15\VISIO.EXE'),
            (Join-Path $pf86 'Microsoft Office\Office15\VISIO.EXE'),
            (Join-Path $pf64 'Microsoft Office\Office15'),
            (Join-Path $pf86 'Microsoft Office\Office15')
        )
        return [PSCustomObject]@{ LocalPath = $loc; AppsTarget = 'ms-settings:appsfeatures'; AppsLabel = 'Apps'; LocalHint = 'Pasta Visio 2013' }
    }
    if ($TaskName -match '(?i)project') {
        $loc = Resolve-FirstExistingPath @(
            (Join-Path $pf64 'Microsoft Office\Office15\WINPROJ.EXE'),
            (Join-Path $pf86 'Microsoft Office\Office15\WINPROJ.EXE'),
            (Join-Path $pf64 'Microsoft Office\Office15'),
            (Join-Path $pf86 'Microsoft Office\Office15')
        )
        return [PSCustomObject]@{ LocalPath = $loc; AppsTarget = 'ms-settings:appsfeatures'; AppsLabel = 'Apps'; LocalHint = 'Pasta Project 2013' }
    }
    if ($TaskName -match '(?i)printer|cloudprinter') {
        return [PSCustomObject]@{ LocalPath = ''; AppsTarget = 'ms-settings:printers'; AppsLabel = 'Impressoras'; LocalHint = 'Sem pasta local (Impressora)' }
    }
    if ($TaskName -match '(?i)chrome') {
        $ch = Find-ChromeExe
        $loc = if ($ch) { $ch } else { '' }
        return [PSCustomObject]@{ LocalPath = $loc; AppsTarget = 'ms-settings:defaultapps'; AppsLabel = 'Padrao'; LocalHint = 'Pasta Google Chrome' }
    }
    return [PSCustomObject]@{ LocalPath = ''; AppsTarget = 'ms-settings:appsfeatures'; AppsLabel = 'Apps'; LocalHint = 'Verificar em Apps Instalados' }
}

function Get-FieldChecklistItems {
    param([object]$UserObj)
    $list = New-Object 'System.Collections.Generic.List[object]'
    if ($null -eq $script:InstallResults -or $script:InstallResults.Count -eq 0) {
        return @()
    }

    $hasBeyondMain = ($null -ne ($script:InstallResults | Where-Object { $_.Task -eq 'BeyondTrust' } | Select-Object -First 1))
    $idx = 0
    foreach ($ir in $script:InstallResults) {
        if ($ir.Task -eq 'Acesso WDS') { continue }
        if ($ir.Task -eq 'BeyondTrust (copia)' -and $hasBeyondMain) { continue }
        $idx++
        $title = if ($ir.Task -eq 'BeyondTrust (copia)') { 'BeyondTrust' } else { $ir.Task }
        $vt = Get-AppVerifyTargets -TaskName $title
        $hasLocal = -not [string]::IsNullOrWhiteSpace($vt.LocalPath)
        $list.Add([PSCustomObject]@{
            Id         = $idx
            Title      = $title
            Status     = $ir.Status
            Detail     = $ir.Detail
            LocalPath  = $vt.LocalPath
            HasLocal   = $hasLocal
            AppsTarget = $vt.AppsTarget
            AppsLabel  = $vt.AppsLabel
            LocalHint  = if ($hasLocal) { $vt.LocalHint } else { 'Local nao encontrado (use ' + $vt.AppsLabel + ')' }
            Target     = if ($hasLocal) { $vt.LocalPath } else { $vt.AppsTarget }
            Opened     = $false
            Checked    = $false
        }) | Out-Null
    }
    return @($list)
}

function Open-FieldChecklistItem {
    param([string]$Target)
    if ([string]::IsNullOrWhiteSpace($Target)) { return $false }
    try {
        if ($Target -like 'ms-settings:*') {
            Start-Process -FilePath $Target -ErrorAction Stop | Out-Null
            return $true
        }
        if ($Target -like '*.cpl' -or $Target -like '*.msc') {
            Start-Process -FilePath $Target -ErrorAction Stop | Out-Null
            return $true
        }
        if (Test-Path -LiteralPath $Target) {
            $item = Get-Item -LiteralPath $Target -Force -ErrorAction SilentlyContinue
            if ($null -ne $item -and -not $item.PSIsContainer) {
                Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $Target + '"') -ErrorAction Stop | Out-Null
            } else {
                Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $Target + '"') -ErrorAction Stop | Out-Null
            }
            return $true
        }
        Start-Process -FilePath $Target -ErrorAction Stop | Out-Null
        return $true
    } catch {
        try {
            if ($Target -like 'ms-settings:*') { Start-Process -FilePath 'explorer.exe' -ArgumentList $Target -ErrorAction Stop | Out-Null; return $true }
            elseif ($Target -like '*.cpl' -or $Target -like '*.msc') { Start-Process -FilePath 'mmc.exe' -ArgumentList $Target -ErrorAction Stop | Out-Null; return $true }
        } catch {}
        return $false
    }
}

function Save-ChecklistSnapshot {
    param([object[]]$Items, [object]$UserObj, [object]$CheckObj)
    $script:ChecklistResults.Clear()
    foreach ($it in $Items) {
        $script:ChecklistResults.Add([PSCustomObject]@{ Title = ($it.Title + ' [' + $it.Status + ']'); Checked = [bool]$it.Checked; OpenedText = $(if ($it.Opened) { 'aberto' } else { 'nao aberto' }) }) | Out-Null
    }
    Build-ReportLines -UserObj $UserObj -CheckObj $CheckObj
}

function Show-FieldChecklistConsole {
    param([object]$UserObj, [object]$CheckObj)
    $items = @(Get-FieldChecklistItems -UserObj $UserObj)
    try { Clear-Host } catch {}
    Write-Host ''
    Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  -  Checklist de Apps Instalados') -FallbackColor Cyan -Bold
    Write-Host ''
    if ($items.Count -eq 0) {
        Write-Host '  Nenhum app foi executado para instalar nesta sessao.' -ForegroundColor Yellow
        $openApps = (Read-Host '  Deseja abrir Apps Instalados mesmo assim? [S/N]').Trim()
        if ($openApps -match '^(?i)(s|sim|y|yes)$') { [void](Open-FieldChecklistItem -Target 'ms-settings:appsfeatures') }
        return @()
    }
    foreach ($it in $items) {
        Write-Host ('  [' + $it.Id + '/' + $items.Count + '] ' + $it.Title + '  (' + $it.Status + ')') -ForegroundColor Cyan
        Write-Host ('        ' + $it.Detail) -ForegroundColor Gray
        $op = (Read-Host '        [L] Local do arquivo   [A] Apps Instalados   [Enter] Pular').Trim()
        if ($op -match '^(?i)l' -and $it.HasLocal) { $it.Opened = Open-FieldChecklistItem -Target $it.LocalPath }
        elseif ($op -match '^(?i)a') { $it.Opened = Open-FieldChecklistItem -Target $it.AppsTarget }
        $chk = (Read-Host '        App verificado e instalado OK? [S/N]').Trim()
        if ($chk -match '^(?i)(s|sim|y|yes)$') { $it.Checked = $true }
        Write-Host ''
    }
    $unchecked = @($items | Where-Object { -not $_.Checked }).Count
    if ($unchecked -gt 0) {
        Write-Host ('  [AVISO] Ainda ha ' + $unchecked + ' app(s) sem marcar como verificado.') -ForegroundColor Yellow
        [void](Read-Host '  Pressione Enter para confirmar conclusao')
    }
    Save-ChecklistSnapshot -Items $items -UserObj $UserObj -CheckObj $CheckObj
    return $items
}

function Show-FieldChecklistWindow {
    param([object]$UserObj, [object]$CheckObj)
    $items = @(Get-FieldChecklistItems -UserObj $UserObj)
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    } catch { return (Show-FieldChecklistConsole -UserObj $UserObj -CheckObj $CheckObj) }

    try {
        [System.Windows.Forms.Application]::EnableVisualStyles()
        $bgDark    = [System.Drawing.Color]::FromArgb(15, 23, 42)
        $bgCard    = [System.Drawing.Color]::FromArgb(30, 41, 59)
        $bgCardHi  = [System.Drawing.Color]::FromArgb(22, 54, 78)
        $bgWarn    = [System.Drawing.Color]::FromArgb(69, 26, 3)
        $fgLight   = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $fgMuted   = [System.Drawing.Color]::FromArgb(148, 163, 184)
        $accent    = [System.Drawing.Color]::FromArgb(14, 165, 233)
        $btnSlate  = [System.Drawing.Color]::FromArgb(51, 65, 85)
        $greenOk   = [System.Drawing.Color]::FromArgb(16, 185, 129)
        $amberWarn = [System.Drawing.Color]::FromArgb(245, 158, 11)
        $redAlert  = [System.Drawing.Color]::FromArgb(239, 68, 68)

        $statusColor = switch ($CheckObj.Status) { 'LIBERADO' { $greenOk } 'DIVERGE' { $redAlert } 'ATENCAO' { $amberWarn } default { $accent } }
        $statusBadge = if ($script:DivergenceOverrideNote) { 'DIVERGENCIA CONFIRMADA' } else { $CheckObj.Status }
        $totalItems  = $items.Count
        $winHeight   = if ($totalItems -eq 0) { 350 } else { [Math]::Min(640, [Math]::Max(390, 260 + ($totalItems * 66))) }

        $form = New-Object System.Windows.Forms.Form
        $form.Text = 'BATFASTDB4 - Checklist de Apps Instalados'
        $form.Size = New-Object System.Drawing.Size(580, $winHeight)
        $form.MinimumSize = New-Object System.Drawing.Size(540, 320)
        $form.BackColor = $bgDark; $form.ForeColor = $fgLight; $form.TopMost = $true
        $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
        $form.StartPosition = 'Manual'
        $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $form.Location = New-Object System.Drawing.Point([Math]::Max(10, $wa.Right - $form.Width - 16), [Math]::Max(10, $wa.Top + 20))

        $hdrPanel = New-Object System.Windows.Forms.Panel
        $hdrPanel.Dock = 'Top'; $hdrPanel.Height = if ($script:DivergenceOverrideNote) { 100 } else { 74 }
        $hdrPanel.BackColor = $bgCard; $hdrPanel.Padding = New-Object System.Windows.Forms.Padding(12, 8, 12, 8)
        $form.Controls.Add($hdrPanel)

        $lblTitle = New-Object System.Windows.Forms.Label
        $lblTitle.Text = 'Checklist - Apps Instalados'
        $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
        $lblTitle.ForeColor = $fgLight; $lblTitle.Location = New-Object System.Drawing.Point(14, 10); $lblTitle.AutoSize = $true
        $hdrPanel.Controls.Add($lblTitle)

        $lblBadge = New-Object System.Windows.Forms.Label
        $lblBadge.Text = $statusBadge; $lblBadge.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
        $lblBadge.ForeColor = $statusColor; $lblBadge.Location = New-Object System.Drawing.Point(360, 14)
        $lblBadge.Width = 188; $lblBadge.TextAlign = 'MiddleRight'
        $hdrPanel.Controls.Add($lblBadge)

        $lblMeta = New-Object System.Windows.Forms.Label
        $lblMeta.Text = ('Host: ' + $hostname + '  |  Serial: ' + $serial + '  |  Maq: ' + $machineShortType)
        $lblMeta.ForeColor = $fgMuted; $lblMeta.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
        $lblMeta.Location = New-Object System.Drawing.Point(15, 36); $lblMeta.Width = 535
        $hdrPanel.Controls.Add($lblMeta)

        $lblSub = New-Object System.Windows.Forms.Label
        $lblSub.Text = 'Confira se cada app executado aparece instalado (Local do arquivo ou Apps).'
        $lblSub.ForeColor = $fgLight; $lblSub.Font = New-Object System.Drawing.Font('Segoe UI', 8.3)
        $lblSub.Location = New-Object System.Drawing.Point(15, 53); $lblSub.Width = 535
        $hdrPanel.Controls.Add($lblSub)

        if ($script:DivergenceOverrideNote) {
            $lblWarn = New-Object System.Windows.Forms.Label
            $lblWarn.Text = 'AVISO: Divergencia confirmada manualmente pelo Field.'
            $lblWarn.BackColor = $bgWarn; $lblWarn.ForeColor = $amberWarn
            $lblWarn.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
            $lblWarn.Location = New-Object System.Drawing.Point(14, 73); $lblWarn.Size = New-Object System.Drawing.Size(534, 20)
            $lblWarn.TextAlign = 'MiddleLeft'; $lblWarn.Padding = New-Object System.Windows.Forms.Padding(6, 0, 0, 0)
            $hdrPanel.Controls.Add($lblWarn)
        }

        $topCtrl = New-Object System.Windows.Forms.Panel
        $topCtrl.Dock = 'Top'; $topCtrl.Height = 62; $topCtrl.BackColor = $bgDark
        $form.Controls.Add($topCtrl)

        $lblProg = New-Object System.Windows.Forms.Label
        $lblProg.Text = ('Verificados: 0 / ' + $totalItems); $lblProg.ForeColor = $fgLight
        $lblProg.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $lblProg.Location = New-Object System.Drawing.Point(15, 9); $lblProg.AutoSize = $true
        $topCtrl.Controls.Add($lblProg)

        $progBar = New-Object System.Windows.Forms.ProgressBar
        $progBar.Location = New-Object System.Drawing.Point(15, 32); $progBar.Size = New-Object System.Drawing.Size(220, 18)
        $progBar.Minimum = 0; $progBar.Maximum = [Math]::Max(1, $totalItems); $progBar.Value = 0
        $topCtrl.Controls.Add($progBar)

        $btnAllApps = New-Object System.Windows.Forms.Button
        $btnAllApps.Text = 'Apps Instalados'
        $btnAllApps.Location = New-Object System.Drawing.Point(248, 17); $btnAllApps.Size = New-Object System.Drawing.Size(124, 34)
        $btnAllApps.BackColor = $btnSlate; $btnAllApps.ForeColor = $fgLight
        $btnAllApps.FlatStyle = 'Flat'; $btnAllApps.FlatAppearance.BorderSize = 0
        $btnAllApps.Font = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Bold)
        $btnAllApps.Cursor = [System.Windows.Forms.Cursors]::Hand
        $btnAllApps.Add_Click({
            [void](Open-FieldChecklistItem -Target 'ms-settings:appsfeatures')
        })
        $topCtrl.Controls.Add($btnAllApps)

        $btnNext = New-Object System.Windows.Forms.Button
        $btnNext.Text = if ($totalItems -gt 0) { 'Iniciar 1 por 1 (1/' + $totalItems + ')' } else { 'Sem apps' }
        $btnNext.Enabled = ($totalItems -gt 0)
        $btnNext.Location = New-Object System.Drawing.Point(380, 17); $btnNext.Size = New-Object System.Drawing.Size(168, 34)
        $btnNext.BackColor = if ($totalItems -gt 0) { $accent } else { $btnSlate }
        $btnNext.ForeColor = [System.Drawing.Color]::White
        $btnNext.FlatStyle = 'Flat'; $btnNext.FlatAppearance.BorderSize = 0
        $btnNext.Font = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Bold)
        $btnNext.Cursor = [System.Windows.Forms.Cursors]::Hand
        $topCtrl.Controls.Add($btnNext)

        $botPanel = New-Object System.Windows.Forms.Panel
        $botPanel.Dock = 'Bottom'; $botPanel.Height = 62; $botPanel.BackColor = $bgCard
        $form.Controls.Add($botPanel)

        $lblSaveMsg = New-Object System.Windows.Forms.Label
        $lblSaveMsg.Text = if ($totalItems -gt 0) { 'Clique em "Iniciar 1 por 1", "Local" ou "Apps" e marque OK.' } else { 'Nenhum app foi instalado nesta sessao.' }
        $lblSaveMsg.ForeColor = $fgMuted; $lblSaveMsg.Font = New-Object System.Drawing.Font('Segoe UI', 8)
        $lblSaveMsg.Location = New-Object System.Drawing.Point(14, 7); $lblSaveMsg.Size = New-Object System.Drawing.Size(534, 16)
        $botPanel.Controls.Add($lblSaveMsg)

        $btnSave = New-Object System.Windows.Forms.Button
        $btnSave.Text = 'Salvar .txt'; $btnSave.Location = New-Object System.Drawing.Point(14, 26); $btnSave.Size = New-Object System.Drawing.Size(130, 28)
        $btnSave.BackColor = $btnSlate; $btnSave.ForeColor = $fgLight
        $btnSave.FlatStyle = 'Flat'; $btnSave.FlatAppearance.BorderSize = 0; $btnSave.Cursor = [System.Windows.Forms.Cursors]::Hand
        $botPanel.Controls.Add($btnSave)

        $btnClose = New-Object System.Windows.Forms.Button
        $btnClose.Text = 'Concluir Checklist'; $btnClose.Location = New-Object System.Drawing.Point(364, 26); $btnClose.Size = New-Object System.Drawing.Size(184, 28)
        $btnClose.BackColor = $greenOk; $btnClose.ForeColor = [System.Drawing.Color]::White
        $btnClose.FlatStyle = 'Flat'; $btnClose.FlatAppearance.BorderSize = 0
        $btnClose.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $btnClose.Cursor = [System.Windows.Forms.Cursors]::Hand
        $botPanel.Controls.Add($btnClose)

        $listPanel = New-Object System.Windows.Forms.Panel
        $listPanel.Dock = 'Fill'; $listPanel.AutoScroll = $true; $listPanel.BackColor = $bgDark
        $listPanel.Padding = New-Object System.Windows.Forms.Padding(12, 4, 12, 8)
        $form.Controls.Add($listPanel)
        $listPanel.BringToFront()

        $rowState = New-Object 'System.Collections.Generic.List[object]'
        $script:CurrentStepIdx = 0
        $script:AllowChecklistClose = $false

        $refreshProgress = {
            $doneCount = 0
            for ($k = 0; $k -lt $items.Count; $k++) {
                if ($items[$k].Checked) { $doneCount++ }
                $st = $rowState[$k]
                if ($items[$k].Checked) { $st.Panel.BackColor = [System.Drawing.Color]::FromArgb(16, 48, 38) }
                elseif ($k -eq $script:CurrentStepIdx -and $items[$k].Opened) { $st.Panel.BackColor = $bgCardHi }
                else { $st.Panel.BackColor = $bgCard }
            }
            $progBar.Value = $doneCount
            $lblProg.Text = ('Verificados: ' + $doneCount + ' / ' + $items.Count)
            $nextIdx = -1
            for ($k = 0; $k -lt $items.Count; $k++) { if (-not $items[$k].Opened) { $nextIdx = $k; break } }
            if ($items.Count -eq 0) {
                $btnNext.Text = 'Sem apps'; $btnNext.BackColor = $btnSlate
            } elseif ($nextIdx -ge 0) {
                $btnNext.Text = if ($nextIdx -eq 0) { 'Iniciar 1 por 1 (1/' + $items.Count + ')' } else { 'Abrir proximo (' + ($nextIdx + 1) + '/' + $items.Count + ')' }
                $btnNext.BackColor = $accent
            } else {
                $btnNext.Text = 'Todos ja abertos!'; $btnNext.BackColor = [System.Drawing.Color]::FromArgb(71, 85, 105)
            }
        }

        if ($totalItems -eq 0) {
            $emptyCard = New-Object System.Windows.Forms.Panel
            $emptyCard.Location = New-Object System.Drawing.Point(14, 14)
            $emptyCard.Size = New-Object System.Drawing.Size(534, 92)
            $emptyCard.BackColor = $bgCard
            $listPanel.Controls.Add($emptyCard)

            $lblEmpty = New-Object System.Windows.Forms.Label
            $lblEmpty.Text = 'Nenhum aplicativo foi executado para instalar nesta sessao.' + [Environment]::NewLine + 'Use o botao abaixo se quiser conferir manualmente os programas.'
            $lblEmpty.ForeColor = $fgLight
            $lblEmpty.Location = New-Object System.Drawing.Point(14, 14)
            $lblEmpty.Size = New-Object System.Drawing.Size(506, 38)
            $emptyCard.Controls.Add($lblEmpty)

            $btnAppwiz = New-Object System.Windows.Forms.Button
            $btnAppwiz.Text = 'Abrir Programas e Recursos (Win32)'
            $btnAppwiz.Location = New-Object System.Drawing.Point(14, 54)
            $btnAppwiz.Size = New-Object System.Drawing.Size(240, 28)
            $btnAppwiz.BackColor = $accent; $btnAppwiz.ForeColor = [System.Drawing.Color]::White
            $btnAppwiz.FlatStyle = 'Flat'; $btnAppwiz.FlatAppearance.BorderSize = 0
            $btnAppwiz.Cursor = [System.Windows.Forms.Cursors]::Hand
            $btnAppwiz.Add_Click({ [void](Open-FieldChecklistItem -Target 'appwiz.cpl') })
            $emptyCard.Controls.Add($btnAppwiz)
        } else {
            $yPos = 6
            for ($i = 0; $i -lt $items.Count; $i++) {
                $item = $items[$i]
                $card = New-Object System.Windows.Forms.Panel
                $card.Location = New-Object System.Drawing.Point(12, $yPos); $card.Size = New-Object System.Drawing.Size(534, 60); $card.BackColor = $bgCard
                $listPanel.Controls.Add($card)

                $chk = New-Object System.Windows.Forms.CheckBox
                $chk.Text = ($item.Id.ToString() + '. ' + $item.Title)
                $chk.Location = New-Object System.Drawing.Point(10, 7); $chk.Size = New-Object System.Drawing.Size(268, 22)
                $chk.ForeColor = $fgLight; $chk.Font = New-Object System.Drawing.Font('Segoe UI', 9.2, [System.Drawing.FontStyle]::Bold); $chk.Tag = $i
                $chk.Add_CheckedChanged({ param($sender, $e) $items[[int]$sender.Tag].Checked = $sender.Checked; & $refreshProgress })
                $card.Controls.Add($chk)

                $stCol = if ($item.Status -in @('OK', 'REBOOT')) { $greenOk } elseif ($item.Status -in @('AVISO', 'CANCELADO')) { $amberWarn } else { $redAlert }
                $lblSt = New-Object System.Windows.Forms.Label
                $lblSt.Text = ('[' + $item.Status + ']')
                $lblSt.ForeColor = $stCol
                $lblSt.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
                $lblSt.Location = New-Object System.Drawing.Point(278, 9); $lblSt.Size = New-Object System.Drawing.Size(92, 18)
                $lblSt.TextAlign = 'MiddleRight'
                $card.Controls.Add($lblSt)

                $detailText = Cut-Text ($item.Detail + '  |  ' + $item.LocalHint) 58
                $lblTip = New-Object System.Windows.Forms.Label
                $lblTip.Text = $detailText; $lblTip.Location = New-Object System.Drawing.Point(28, 32); $lblTip.Size = New-Object System.Drawing.Size(344, 19)
                $lblTip.ForeColor = $fgMuted; $lblTip.Font = New-Object System.Drawing.Font('Segoe UI', 7.8)
                $card.Controls.Add($lblTip)

                $btnLocal = New-Object System.Windows.Forms.Button
                $btnLocal.Text = 'Local'; $btnLocal.Location = New-Object System.Drawing.Point(378, 16); $btnLocal.Size = New-Object System.Drawing.Size(66, 28)
                $btnLocal.BackColor = if ($item.HasLocal) { $btnSlate } else { [System.Drawing.Color]::FromArgb(38, 48, 63) }
                $btnLocal.ForeColor = if ($item.HasLocal) { $fgLight } else { $fgMuted }
                $btnLocal.Enabled = $item.HasLocal
                $btnLocal.FlatStyle = 'Flat'; $btnLocal.FlatAppearance.BorderSize = 0
                $btnLocal.Cursor = [System.Windows.Forms.Cursors]::Hand; $btnLocal.Tag = $i
                $btnLocal.Add_Click({
                    param($sender, $e)
                    $ti = [int]$sender.Tag
                    $okOpen = Open-FieldChecklistItem -Target $items[$ti].LocalPath
                    $items[$ti].Opened = $true; $script:CurrentStepIdx = $ti
                    if ($okOpen) {
                        $sender.Text = 'Aberto'; $sender.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                        $lblSaveMsg.Text = 'Pasta/arquivo aberto: ' + $items[$ti].Title; $lblSaveMsg.ForeColor = $accent
                    } else {
                        $lblSaveMsg.Text = 'Local nao encontrado. Tente clicar em "' + $items[$ti].AppsLabel + '".'; $lblSaveMsg.ForeColor = $amberWarn
                    }
                    & $refreshProgress
                })
                $card.Controls.Add($btnLocal)

                $btnApps = New-Object System.Windows.Forms.Button
                $btnApps.Text = $item.AppsLabel; $btnApps.Location = New-Object System.Drawing.Point(450, 16); $btnApps.Size = New-Object System.Drawing.Size(74, 28)
                $btnApps.BackColor = $btnSlate; $btnApps.ForeColor = $fgLight
                $btnApps.FlatStyle = 'Flat'; $btnApps.FlatAppearance.BorderSize = 0
                $btnApps.Cursor = [System.Windows.Forms.Cursors]::Hand; $btnApps.Tag = $i
                $btnApps.Add_Click({
                    param($sender, $e)
                    $ti = [int]$sender.Tag
                    $okOpen = Open-FieldChecklistItem -Target $items[$ti].AppsTarget
                    $items[$ti].Opened = $true; $script:CurrentStepIdx = $ti
                    if ($okOpen) {
                        $sender.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                        $lblSaveMsg.Text = 'Aberto ' + $items[$ti].AppsLabel + ' para conferir ' + $items[$ti].Title; $lblSaveMsg.ForeColor = $accent
                    } else {
                        $lblSaveMsg.Text = 'Nao foi possivel abrir ' + $items[$ti].AppsTarget; $lblSaveMsg.ForeColor = $amberWarn
                    }
                    & $refreshProgress
                })
                $card.Controls.Add($btnApps)

                $rowState.Add([PSCustomObject]@{ Panel = $card; Check = $chk; BtnLocal = $btnLocal; BtnApps = $btnApps }) | Out-Null
                $yPos += 66
            }
        }

        $btnNext.Add_Click({
            $nextIdx = -1
            for ($k = 0; $k -lt $items.Count; $k++) { if (-not $items[$k].Opened) { $nextIdx = $k; break } }
            if ($nextIdx -lt 0) { $lblSaveMsg.Text = 'Todos os apps ja foram abertos. Marque OK e conclua.'; $lblSaveMsg.ForeColor = $greenOk; return }
            $it = $items[$nextIdx]
            $okOpen = Open-FieldChecklistItem -Target $it.Target
            $it.Opened = $true; $script:CurrentStepIdx = $nextIdx
            $st = $rowState[$nextIdx]; $listPanel.ScrollControlIntoView($st.Panel)
            if ($okOpen) {
                if ($it.HasLocal) {
                    $st.BtnLocal.Text = 'Aberto'; $st.BtnLocal.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                } else {
                    $st.BtnApps.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                }
                $lblSaveMsg.Text = ('[' + ($nextIdx + 1) + '/' + $items.Count + '] Aberto: ' + $it.Title); $lblSaveMsg.ForeColor = $accent
            } else {
                $lblSaveMsg.Text = 'Nao foi possivel abrir "' + $it.Title + '" automaticamente.'; $lblSaveMsg.ForeColor = $amberWarn
            }
            & $refreshProgress
        })

        $btnSave.Add_Click({
            Save-ChecklistSnapshot -Items $items -UserObj $UserObj -CheckObj $CheckObj
            $lblSaveMsg.Text = Cut-Text (Save-ReportTxt) 76; $lblSaveMsg.ForeColor = $greenOk
        })

        $confirmFinish = {
            if ($items.Count -eq 0) { return $true }
            $unchecked = @($items | Where-Object { -not $_.Checked }).Count
            if ($unchecked -gt 0) {
                $res = [System.Windows.Forms.MessageBox]::Show(
                    ('Ainda existem ' + $unchecked + ' app(s) sem marcar como verificado.' + [Environment]::NewLine + 'Tem certeza que deseja concluir o checklist mesmo assim?'),
                    'Checklist - Confirmacao',
                    [System.Windows.Forms.MessageBoxButtons]::YesNo,
                    [System.Windows.Forms.MessageBoxIcon]::Warning,
                    [System.Windows.Forms.MessageBoxDefaultButton]::Button2
                )
                return ($res -eq [System.Windows.Forms.DialogResult]::Yes)
            }
            return $true
        }

        $btnClose.Add_Click({
            if (& $confirmFinish) {
                $script:AllowChecklistClose = $true
                $form.Close()
            }
        })

        $form.Add_FormClosing({
            param($sender, $e)
            if (-not $script:AllowChecklistClose) {
                if (-not (& $confirmFinish)) {
                    $e.Cancel = $true
                } else {
                    $script:AllowChecklistClose = $true
                }
            }
        })

        & $refreshProgress
        [void]$form.ShowDialog()
        $form.Dispose()
    } catch { return (Show-FieldChecklistConsole -UserObj $UserObj -CheckObj $CheckObj) }

    Save-ChecklistSnapshot -Items $items -UserObj $UserObj -CheckObj $CheckObj
    return $items
}

# ==============================================================================
# 4. INSTALADOR AUTOMATIZADO (BEYONDTRUST, OFFICE/VISIO/PROJECT, PRINTER, CHROME)
# ==============================================================================
function Clear-BackgroundInstallers {
    Write-InfoLog '  [LIMPEZA] Encerrando processos de instalacao em segundo plano (msiexec / ose)...' DarkYellow
    & taskkill.exe /f /im msiexec.exe /t >$null 2>&1
    & taskkill.exe /f /im ose.exe /t >$null 2>&1
    try { Restart-Service -Name msiserver -Force -ErrorAction SilentlyContinue } catch {}
    Start-Sleep -Seconds 2
}

function Connect-ShareWithSavedCreds {
    param([string]$ShareRoot, [string]$CheckPath)
    if (-not [string]::IsNullOrWhiteSpace($CheckPath) -and (Test-Path -LiteralPath $CheckPath)) { return $true }
    if ([string]::IsNullOrWhiteSpace($script:NetUser) -or $null -eq $script:NetSecurePass) { return $false }
    $targetShare = if ($ShareRoot -match '^\\\\[^\\]+$') { $ShareRoot + '\IPC$' } else { $ShareRoot }
    $plain = $null
    try {
        $plain = ConvertFrom-SecureToPlain $script:NetSecurePass
        & net.exe use $targetShare /delete /y >$null 2>&1
        $out = & net.exe use $targetShare ('/user:' + $script:NetUser) $plain /persistent:no 2>&1
        if ($LASTEXITCODE -eq 0) {
            if (-not ($script:MountedShares -contains $targetShare)) { $script:MountedShares.Add($targetShare) | Out-Null }
            Start-Sleep -Milliseconds 500
            if ([string]::IsNullOrWhiteSpace($CheckPath)) { return $true }
            return (Test-Path -LiteralPath $CheckPath)
        } else {
            Write-InfoLog ('  [ERRO] Falha ao autenticar em ' + $targetShare + ': ' + ($out -join ' ')) Red
            return $false
        }
    } finally { $plain = $null }
}

function Request-NetworkLoginOnce {
    param([string]$TargetRoot = $NetworkRoot, [string]$CheckPath = $NetworkCheckPath)
    if (-not [string]::IsNullOrWhiteSpace($CheckPath) -and (Test-Path -LiteralPath $CheckPath)) {
        Write-InfoLog ('  [OK] Acesso liberado automaticamente em ' + $TargetRoot) Green
        return $true
    }
    if (-not [string]::IsNullOrWhiteSpace($script:NetUser) -and $null -ne $script:NetSecurePass) {
        if (Connect-ShareWithSavedCreds -ShareRoot $TargetRoot -CheckPath $CheckPath) { return $true }
    }
    Write-Host ''
    Write-Host ('  A rede ' + $TargetRoot + ' solicitou autenticacao.') -ForegroundColor Yellow
    Write-Host '  Informe seu usuario e senha UMA UNICA VEZ (nao sera gravado em disco).' -ForegroundColor Gray
    Write-Host ''
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $u = (Read-Host '  Usuario de rede (ex: DOMINIO\usuario ou email)').Trim()
        if ([string]::IsNullOrWhiteSpace($u)) { return $false }
        $p = Read-Host '  Senha de rede' -AsSecureString
        $script:NetUser = $u; $script:NetSecurePass = $p
        Write-Host ('  Conectando em ' + $TargetRoot + '...') -ForegroundColor DarkGray
        if (Connect-ShareWithSavedCreds -ShareRoot $TargetRoot -CheckPath $CheckPath) {
            Write-InfoLog ('  [OK] Autenticado em ' + $TargetRoot + ' com sucesso!') Green
            return $true
        }
        Write-Host ('  [AVISO] Tentativa ' + $attempt + '/3 falhou. Verifique usuario/senha ou VPN/rede.') -ForegroundColor Yellow
        $script:NetUser = $null; $script:NetSecurePass = $null
    }
    return $false
}

function Get-OfficeLogStatus {
    param(
        [string]$LogDir,
        [string]$LogPrefix,
        [datetime]$StartedAfter
    )
    $result = [PSCustomObject]@{
        Found         = $false
        LogPath       = ''
        LastWriteTime = $null
        Done          = $false
        Success       = $false
        NeedsReboot   = $false
        ExitCode      = $null
        Reason        = ''
    }
    if ([string]::IsNullOrWhiteSpace($LogDir) -or -not (Test-Path -LiteralPath $LogDir)) { return $result }
    try {
        $files = @(Get-ChildItem -LiteralPath $LogDir -Filter ($LogPrefix + '*.txt') -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -ge $StartedAfter.AddSeconds(-5) } |
            Sort-Object -Property LastWriteTime -Descending)
        if ($files.Count -eq 0) { return $result }

        $latest = $files[0]
        $result.Found = $true
        $result.LogPath = $latest.FullName
        $result.LastWriteTime = $latest.LastWriteTime

        # Le o final do log com FileShare.ReadWrite para nao travar o setup.exe
        $fs = [System.IO.File]::Open($latest.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $maxBytes = 24576
            if ($fs.Length -gt $maxBytes) {
                [void]$fs.Seek(-$maxBytes, [System.IO.SeekOrigin]::End)
            }
            $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::Default, $true)
            $tail = $sr.ReadToEnd()
            $sr.Close()
        } finally {
            $fs.Close()
        }

        if ($tail -match '(?i)(Return code\s*[:=]\s*|Setup exit code\s*[:=]\s*|exit code\s*[:=]\s*)(0|3010|1641)\b') {
            $ec = [int]$Matches[2]
            $result.Done = $true
            $result.Success = $true
            $result.ExitCode = $ec
            $result.NeedsReboot = ($ec -eq 3010 -or $ec -eq 1641)
            $result.Reason = ('codigo ' + $ec + ' no log')
            return $result
        }
        if ($tail -match '(?i)(Catalyst execution finished|Successfully installed product|Final status\s*:\s*Success|Exiting setup|Setup completed successfully|Stop:.*Catalyst)') {
            $result.Done = $true
            $result.Success = $true
            if ($tail -match '(?i)(reboot is required|3010|restart required|reinicializa)') {
                $result.NeedsReboot = $true
                $result.ExitCode = 3010
            } else {
                $result.ExitCode = 0
            }
            $result.Reason = 'fim confirmado no log do Office'
            return $result
        }
    } catch {}
    return $result
}

function Test-OfficeProductPresent {
    param([string[]]$ExeCandidates, [string]$RegNamePattern)
    $exeOk = $false
    foreach ($ep in $ExeCandidates) {
        if (-not [string]::IsNullOrWhiteSpace($ep) -and (Test-Path -LiteralPath $ep)) {
            $exeOk = $true
            break
        }
    }
    if (-not $exeOk) { return $false }
    foreach ($regPath in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )) {
        $hit = Get-ItemProperty -Path $regPath -ErrorAction SilentlyContinue |
            Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.DisplayName) -and [string]$_.DisplayName -match $RegNamePattern } |
            Select-Object -First 1
        if ($null -ne $hit) { return $true }
    }
    return $false
}

function Stop-StuckOfficeSetup {
    param([System.Diagnostics.Process]$MainProc, [datetime]$StartedAfter)
    try {
        if ($null -ne $MainProc -and -not $MainProc.HasExited) {
            & taskkill.exe /f /pid $MainProc.Id /t >$null 2>&1
        }
    } catch {}
    # Encerra apenas ose.exe / setup.exe residuais iniciados apos o inicio desta etapa
    try {
        foreach ($pn in @('ose', 'DW20', 'dwwin')) {
            foreach ($p in @(Get-Process -Name $pn -ErrorAction SilentlyContinue)) {
                try {
                    if ($p.StartTime -ge $StartedAfter.AddSeconds(-5)) {
                        Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
                    }
                } catch {
                    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
                }
            }
        }
    } catch {}
    Start-Sleep -Seconds 1
}

function Invoke-InstallerWithRetry {
    param(
        [string]$Label,
        [string]$FilePath,
        [string]$ArgumentList,
        [string]$WorkingDirectory = '',
        [bool]$ShowTimer = $false,
        [string]$OfficeLogDir = '',
        [string]$OfficeLogPrefix = '',
        [string[]]$OfficeExeCandidates = @(),
        [string]$OfficeRegPattern = ''
    )
    $isOfficeWatch = (-not [string]::IsNullOrWhiteSpace($OfficeLogDir) -and -not [string]::IsNullOrWhiteSpace($OfficeLogPrefix))
    for ($try = 1; $try -le $MaxRetries; $try++) {
        Write-InfoLog ('  [' + $Label + '] Tentativa ' + $try + '/' + $MaxRetries + '...') Cyan
        $attemptStart = Get-Date
        $exitedEarly = $false
        $earlyExitCode = 0
        $earlyReason = ''
        $wasPresentBefore = $false
        if ($isOfficeWatch -and $OfficeExeCandidates.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace($OfficeRegPattern)) {
            $wasPresentBefore = Test-OfficeProductPresent -ExeCandidates $OfficeExeCandidates -RegNamePattern $OfficeRegPattern
        }

        try {
            $spArgs = @{ FilePath = $FilePath; PassThru = $true }
            if (-not [string]::IsNullOrWhiteSpace($ArgumentList)) { $spArgs['ArgumentList'] = $ArgumentList }
            if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory) -and (Test-Path -LiteralPath $WorkingDirectory)) { $spArgs['WorkingDirectory'] = $WorkingDirectory }
            $proc = Start-Process @spArgs
            if ($ShowTimer) {
                $sw = [System.Diagnostics.Stopwatch]::StartNew()
                $doneDetectedAt = $null
                $detectedCode = 0
                $detectedReason = ''
                $lastPollAt = -5
                $lastMsiCpu = -1.0
                $msiIdleSince = $null

                while (-not $proc.HasExited) {
                    $elapsedSec = [int][Math]::Floor($sw.Elapsed.TotalSeconds)
                    $statusTxt = 'Instalando silenciosamente...'

                    if ($isOfficeWatch -and (($elapsedSec - $lastPollAt) -ge 3)) {
                        $lastPollAt = $elapsedSec
                        $logSt = Get-OfficeLogStatus -LogDir $OfficeLogDir -LogPrefix $OfficeLogPrefix -StartedAfter $attemptStart

                        if ($logSt.Done) {
                            if ($null -eq $doneDetectedAt) {
                                $doneDetectedAt = Get-Date
                                $detectedCode = if ($null -ne $logSt.ExitCode) { [int]$logSt.ExitCode } else { 0 }
                                $detectedReason = $logSt.Reason
                            }
                        } elseif (-not $wasPresentBefore -and $elapsedSec -ge 45 -and $OfficeExeCandidates.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace($OfficeRegPattern)) {
                            $nowPresent = Test-OfficeProductPresent -ExeCandidates $OfficeExeCandidates -RegNamePattern $OfficeRegPattern
                            $logQuietSec = if ($null -ne $logSt.LastWriteTime) { ((Get-Date) - $logSt.LastWriteTime).TotalSeconds } else { 0 }
                            if ($nowPresent -and ($logQuietSec -ge 30 -or -not $logSt.Found)) {
                                # Confirma que nenhum msiexec esta usando CPU ativamente
                                $msiCpuNow = 0.0
                                foreach ($mp in @(Get-Process -Name 'msiexec' -ErrorAction SilentlyContinue)) {
                                    try { $msiCpuNow += [double]$mp.CPU } catch {}
                                }
                                if ([Math]::Abs($msiCpuNow - $lastMsiCpu) -lt 0.2) {
                                    if ($null -eq $msiIdleSince) { $msiIdleSince = Get-Date }
                                } else {
                                    $msiIdleSince = $null
                                }
                                $lastMsiCpu = $msiCpuNow
                                if ($null -ne $msiIdleSince -and ((Get-Date) - $msiIdleSince).TotalSeconds -ge 15) {
                                    if ($null -eq $doneDetectedAt) {
                                        $doneDetectedAt = Get-Date
                                        $detectedCode = 0
                                        $detectedReason = 'app detectado e log inativo'
                                    }
                                }
                            } else {
                                $msiIdleSince = $null
                            }
                        }
                    }

                    if ($null -ne $doneDetectedAt) {
                        $graceLeft = 10 - [int][Math]::Floor(((Get-Date) - $doneDetectedAt).TotalSeconds)
                        if ($graceLeft -le 0) {
                            $exitedEarly = $true
                            $earlyExitCode = $detectedCode
                            $earlyReason = $detectedReason
                            Write-Host ''
                            Write-InfoLog ('  [OK] ' + $Label + ' finalizado (' + $earlyReason + '). Liberando processo residual...') Green
                            Stop-StuckOfficeSetup -MainProc $proc -StartedAfter $attemptStart
                            break
                        }
                        $statusTxt = ('Concluido! Liberando em ' + $graceLeft + 's...')
                    }

                    Write-Host ("`r  [" + $Label + '] ' + $statusTxt + ' [' + $sw.Elapsed.ToString('mm\:ss') + ']      ') -NoNewline -ForegroundColor DarkCyan
                    Start-Sleep -Seconds 1
                    try { $proc.Refresh() } catch {}
                }
                $sw.Stop(); Write-Host ''
                $script:InstallLogLines.Add('[' + (Get-Date).ToString('HH:mm:ss') + ']   [' + $Label + '] Duracao: ' + $sw.Elapsed.ToString('mm\:ss')) | Out-Null
            } else {
                $proc.WaitForExit()
            }

            if ($exitedEarly) {
                $code = $earlyExitCode
            } else {
                try { $proc.WaitForExit() } catch {}
                $code = if ($null -ne $proc.ExitCode) { [int]$proc.ExitCode } else { -1 }
            }
        } catch {
            $code = -1
            Write-InfoLog ('  [ERRO] Excecao ao executar ' + $Label + ': ' + $_.Exception.Message) Red
        }

        if ($code -eq 0) { Write-InfoLog ('  [OK] ' + $Label + ' concluido (codigo 0).') Green; return 'OK' }
        if ($code -eq 3010 -or $code -eq 1641) {
            $script:NeedsReboot = $true
            Write-InfoLog ('  [OK] ' + $Label + ' concluido (codigo ' + $code + ' - reinicio pendente).') Green
            return 'REBOOT'
        }
        if ($code -eq 1602) {
            Write-InfoLog ('  [AVISO] Instalacao de ' + $Label + ' cancelada (codigo 1602).') Yellow
            if (-not (Read-YesNo ('Deseja tentar instalar ' + $Label + ' novamente?') $false)) { return 'CANCELADO' }
            continue
        }
        Write-InfoLog ('  [AVISO] ' + $Label + ' retornou erro (codigo ' + $code + ').') Yellow
        if ($code -eq 1618) { Write-InfoLog '  [INFO] Outra instalacao/atualizacao em segundo plano (erro 1618).' Yellow }
        if ($try -lt $MaxRetries) {
            Clear-BackgroundInstallers
            Write-InfoLog ('  Aguardando ' + $RetryWaitSeconds + 's para tentar novamente...') DarkGray
            Start-Sleep -Seconds $RetryWaitSeconds
        } else { return ('FALHA (' + $code + ')') }
    }
    return 'FALHA'
}

function New-OfficeSilentConfig {
    param([string]$SetupExePath, [string]$DefaultProductId, [string]$HintPattern)
    $setupDir = Split-Path -Parent $SetupExePath
    $wwDirs = @(Get-ChildItem -LiteralPath $setupDir -Directory -Filter '*.ww' -ErrorAction SilentlyContinue)
    $wwDir = $null
    if ($wwDirs.Count -gt 0) {
        if (-not [string]::IsNullOrWhiteSpace($HintPattern)) { $wwDir = $wwDirs | Where-Object { $_.Name -match $HintPattern } | Select-Object -First 1 }
        if ($null -eq $wwDir) { $wwDir = $wwDirs | Select-Object -First 1 }
    }
    $productId = $DefaultProductId; $xmlDoc = $null
    if ($null -ne $wwDir) {
        $derived = $wwDir.Name -replace '(?i)\.ww$', ''
        if (-not [string]::IsNullOrWhiteSpace($derived)) { $productId = $derived }
        $origCfg = Join-Path $wwDir.FullName 'config.xml'
        if (Test-Path -LiteralPath $origCfg) {
            try {
                $parsed = New-Object System.Xml.XmlDocument; $parsed.Load($origCfg)
                if ($null -ne $parsed.Configuration) {
                    $xmlDoc = $parsed
                    if (-not [string]::IsNullOrWhiteSpace($parsed.Configuration.Product)) { $productId = $parsed.Configuration.Product }
                }
            } catch {}
        }
    }
    if ($null -eq $xmlDoc) {
        [xml]$xmlDoc = '<Configuration Product="' + [Security.SecurityElement]::Escape($productId) + '"></Configuration>'
    }
    $cfgNode = $xmlDoc.Configuration
    foreach ($old in @($cfgNode.SelectNodes('Display'))) { [void]$cfgNode.RemoveChild($old) }
    foreach ($old in @($cfgNode.SelectNodes('Setting[@Id="SETUP_REBOOT" or @Id="REBOOT"]'))) { [void]$cfgNode.RemoveChild($old) }
    foreach ($old in @($cfgNode.SelectNodes('Logging'))) { [void]$cfgNode.RemoveChild($old) }

    $display = $xmlDoc.CreateElement('Display')
    $display.SetAttribute('Level', 'none'); $display.SetAttribute('CompletionNotice', 'no')
    $display.SetAttribute('SuppressModal', 'yes'); $display.SetAttribute('AcceptEula', 'yes')
    [void]$cfgNode.AppendChild($display)

    $safePid   = ($productId -replace '[^a-zA-Z0-9_-]', '_')
    $logDir    = $env:TEMP
    if ([string]::IsNullOrWhiteSpace($logDir) -or -not (Test-Path -LiteralPath $logDir)) { $logDir = Join-Path $env:WINDIR 'Temp' }
    $logPrefix = ('OfficeSetup_' + $safePid + '_')

    $logging = $xmlDoc.CreateElement('Logging')
    $logging.SetAttribute('Type', 'standard'); $logging.SetAttribute('Path', $logDir)
    $logging.SetAttribute('Template', ($logPrefix + '(*).txt'))
    [void]$cfgNode.AppendChild($logging)

    $sr = $xmlDoc.CreateElement('Setting'); $sr.SetAttribute('Id', 'SETUP_REBOOT'); $sr.SetAttribute('Value', 'Never'); [void]$cfgNode.AppendChild($sr)
    $rb = $xmlDoc.CreateElement('Setting'); $rb.SetAttribute('Id', 'REBOOT'); $rb.SetAttribute('Value', 'ReallySuppress'); [void]$cfgNode.AppendChild($rb)

    $outDir = Join-Path $env:WINDIR 'Temp'
    if (-not (Test-Path -LiteralPath $outDir)) { $outDir = $env:TEMP }
    $outXml = Join-Path $outDir ('office_silent_' + $safePid + '_' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.xml')

    $settings = New-Object System.Xml.XmlWriterSettings
    $settings.Encoding = New-Object System.Text.UTF8Encoding($false); $settings.Indent = $true
    $writer = [System.Xml.XmlWriter]::Create($outXml, $settings)
    try { $xmlDoc.Save($writer) } finally { $writer.Close() }
    return [PSCustomObject]@{ XmlPath = $outXml; ProductId = $productId; LogDir = $logDir; LogPrefix = $logPrefix }
}

function Invoke-OfficeProductSilent {
    param([string]$Label, [string]$SetupExePath, [string]$DefaultProductId, [string]$HintPattern)
    if (-not (Test-Path -LiteralPath $SetupExePath)) {
        Write-InfoLog ('  [ERRO] setup.exe nao encontrado: ' + $SetupExePath) Red
        return 'FALHOU (setup.exe ausente)'
    }
    $setupDir = Split-Path -Parent $SetupExePath
    $cfg = New-OfficeSilentConfig -SetupExePath $SetupExePath -DefaultProductId $DefaultProductId -HintPattern $HintPattern
    $pf64 = $env:ProgramFiles
    $pf86 = ${env:ProgramFiles(x86)}
    if ($Label -match '(?i)visio') {
        $exeCands = @((Join-Path $pf64 'Microsoft Office\Office15\VISIO.EXE'), (Join-Path $pf86 'Microsoft Office\Office15\VISIO.EXE'))
        $regPat = '(?i)Microsoft Visio.*2013'
    } elseif ($Label -match '(?i)project') {
        $exeCands = @((Join-Path $pf64 'Microsoft Office\Office15\WINPROJ.EXE'), (Join-Path $pf86 'Microsoft Office\Office15\WINPROJ.EXE'))
        $regPat = '(?i)Microsoft Project.*2013'
    } else {
        $exeCands = @((Join-Path $pf64 'Microsoft Office\Office15\WINWORD.EXE'), (Join-Path $pf86 'Microsoft Office\Office15\WINWORD.EXE'))
        $regPat = '(?i)Microsoft Office.*(Standard|Professional).*2013'
    }

    Write-InfoLog ('  [OK] Config silenciosa gerada para Product="' + $cfg.ProductId + '" (AcceptEula=yes, Level=none)') Green
    Write-InfoLog '  Instalacao em andamento (avanca sozinho assim que o Office concluir)...' Gray
    try {
        $res = Invoke-InstallerWithRetry -Label $Label -FilePath $SetupExePath -ArgumentList ('/config "' + $cfg.XmlPath + '"') -WorkingDirectory $setupDir -ShowTimer $true `
            -OfficeLogDir $cfg.LogDir -OfficeLogPrefix $cfg.LogPrefix -OfficeExeCandidates $exeCands -OfficeRegPattern $regPat
        if ($res -like 'FALHA*') {
            Write-InfoLog ('  [DICA] Confira o log em: ' + (Join-Path $cfg.LogDir ($cfg.LogPrefix + '*.txt'))) DarkYellow
        }
        return $res
    } finally {
        if (Test-Path -LiteralPath $cfg.XmlPath) { Remove-Item -LiteralPath $cfg.XmlPath -Force -ErrorAction SilentlyContinue }
    }
}

function Get-BeyondTrustParamsFromFile {
    param([string]$Folder)
    $result = @{ TenantId = ''; InstallationId = ''; InstallationKey = ''; ServiceUri = ''; GroupId = ''; Ic3Mode = '1'; FoundFile = '' }
    $txtFiles = @(Get-ChildItem -LiteralPath $Folder -Filter '*.txt' -File -ErrorAction SilentlyContinue | Sort-Object -Property Name)
    $ordered = New-Object 'System.Collections.Generic.List[object]'
    foreach ($f in $txtFiles) { if ($f.Name -match '(?i)procedimento') { $ordered.Add($f) | Out-Null } }
    foreach ($f in $txtFiles) { if ($f.Name -notmatch '(?i)procedimento') { $ordered.Add($f) | Out-Null } }
    foreach ($file in $ordered) {
        $content = [IO.File]::ReadAllText($file.FullName, [Text.UTF8Encoding]::new($false))
        if ($content -match 'TENANTID\s*=\s*"([^"]+)"')        { $result.TenantId        = $Matches[1].Trim(); $result.FoundFile = $file.Name }
        if ($content -match 'INSTALLATIONID\s*=\s*"([^"]+)"')  { $result.InstallationId  = $Matches[1].Trim() }
        if ($content -match 'INSTALLATIONKEY\s*=\s*"([^"]+)"') { $result.InstallationKey = $Matches[1].Trim() }
        if ($content -match 'SERVICEURI\s*=\s*"([^"]+)"')      { $result.ServiceUri      = $Matches[1].Trim() }
        if ($content -match 'GROUPID\s*=\s*"([^"]+)"')         { $result.GroupId         = $Matches[1].Trim() }
        if ($content -match 'IC3MODE\s*=\s*"?(\d+)"?')         { $result.Ic3Mode         = $Matches[1].Trim() }
        if (-not [string]::IsNullOrWhiteSpace($result.TenantId) -and -not [string]::IsNullOrWhiteSpace($result.InstallationKey)) { return $result }
    }
    return $result
}

function Get-ServerSharesFromNetView {
    param([string]$ServerUnc)
    $shares = @()
    $out = & net.exe view $ServerUnc 2>&1
    if ($LASTEXITCODE -ne 0) { return [PSCustomObject]@{ Ok = $false; Shares = @(); Error = ($out -join ' ') } }
    $afterSep = $false
    foreach ($line in $out) {
        $trimmed = ([string]$line).Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }
        if ($trimmed -match '^-{5,}$') { $afterSep = $true; continue }
        if (-not $afterSep) { continue }
        if ($trimmed -match '^(Comando conclu|The command completed)') { break }
        $parts = $trimmed -split '\s{2,}'
        if ($parts.Count -ge 2) { $shares += [PSCustomObject]@{ Name = $parts[0].Trim(); Type = $parts[1].Trim() } }
    }
    return [PSCustomObject]@{ Ok = $true; Shares = $shares; Error = '' }
}

function Install-CloudPrinterAuto {
    try {
        $spSvc = Get-Service -Name Spooler -ErrorAction SilentlyContinue
        if ($null -ne $spSvc -and $spSvc.Status -ne 'Running') { Start-Service -Name Spooler -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
    } catch {}

    $nv = Get-ServerSharesFromNetView -ServerUnc $PrinterServer
    if (-not $nv.Ok) {
        $authOk = $false
        if (-not [string]::IsNullOrWhiteSpace($script:NetUser) -and $null -ne $script:NetSecurePass) {
            $authOk = Connect-ShareWithSavedCreds -ShareRoot ($PrinterServer + '\IPC$') -CheckPath ''
        } elseif ($nv.Error -match '(?i)(acesso negado|access is denied|logon|credenc|senha|password|erro de sistema 5|error 5|1326)') {
            $authOk = Request-NetworkLoginOnce -TargetRoot ($PrinterServer + '\IPC$') -CheckPath ''
        }
        if ($authOk) { $nv = Get-ServerSharesFromNetView -ServerUnc $PrinterServer }
    }

    $printerShares = if ($nv.Ok) { @($nv.Shares | Where-Object { $_.Type -match '(?i)^(print|impres)' }) } else { @() }
    $diskShares    = if ($nv.Ok) { @($nv.Shares | Where-Object { $_.Type -match '(?i)^(disk|disco)' }) } else { @() }

    $cloudDisk = $diskShares | Where-Object { $_.Name -match '(?i)cloudprinter|cloud\s*printer' } | Select-Object -First 1
    if ($null -ne $cloudDisk) {
        $diskPath = $PrinterServer.TrimEnd('\') + '\' + $cloudDisk.Name
        $inst = Get-ChildItem -LiteralPath $diskPath -File -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '(?i)cloudprinter' -and $_.Extension -match '(?i)\.(exe|bat|cmd|msi)$' } | Select-Object -First 1
        if ($null -ne $inst) {
            $iArgs = if ($inst.Extension -match '(?i)\.msi$') { '/i "' + $inst.FullName + '" /qn /norestart' } else { '' }
            $iExe  = if ($inst.Extension -match '(?i)\.msi$') { 'msiexec.exe' } else { $inst.FullName }
            $res = Invoke-InstallerWithRetry -Label 'CloudPrinter' -FilePath $iExe -ArgumentList $iArgs -WorkingDirectory $diskPath
            Add-InstallResult 'CloudPrinter' $res ('Executado: ' + $inst.Name)
            return
        }
    }

    $targetShare = $PrinterShareName.Trim()
    if ([string]::IsNullOrWhiteSpace($targetShare)) {
        $mp = $printerShares | Where-Object { $_.Name -match '(?i)cloudprinter|cloud\s*printer|cloud' } | Select-Object -First 1
        if ($null -ne $mp) { $targetShare = $mp.Name }
        elseif ($printerShares.Count -eq 1) { $targetShare = $printerShares[0].Name }
        else { $targetShare = 'CloudPrinter' }
    }

    $printerUnc = $PrinterServer.TrimEnd('\') + '\' + $targetShare
    Write-InfoLog ('  Conectando impressora automaticamente: ' + $printerUnc) Cyan
    $gaProc = Start-Process -FilePath 'rundll32.exe' -ArgumentList ('printui.dll,PrintUIEntry /ga /n "' + $printerUnc + '" /q') -Wait -PassThru
    $gaCode = if ($null -ne $gaProc.ExitCode) { [int]$gaProc.ExitCode } else { -1 }
    try { Restart-Service -Name Spooler -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 } catch {}

    $installedNow = $null
    try { $installedNow = Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -like ('*' + $targetShare + '*') -or $_.ShareName -like ('*' + $targetShare + '*') } | Select-Object -First 1 } catch {}

    $addErr = ''
    if ($null -eq $installedNow) {
        try { Add-Printer -ConnectionName $printerUnc -ErrorAction Stop; Start-Sleep -Seconds 1 }
        catch {
            $addErr = $_.Exception.Message
            & rundll32.exe printui.dll,PrintUIEntry /in /n "$printerUnc" /q | Out-Null
            Start-Sleep -Seconds 2
        }
        try { $installedNow = Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -like ('*' + $targetShare + '*') -or $_.ShareName -like ('*' + $targetShare + '*') } | Select-Object -First 1 } catch {}
    }

    if ($null -ne $installedNow) {
        Write-InfoLog ('  [OK] Impressora instalada: ' + $installedNow.Name) Green
        Add-InstallResult 'CloudPrinter' 'OK' ('Instalada: ' + $installedNow.Name + ' (todos usuarios)')
    } elseif ($gaCode -eq 0 -and $nv.Ok -and ($printerShares.Name -contains $targetShare)) {
        Write-InfoLog ('  [OK] Conexao global registrada para ' + $printerUnc) Green
        Add-InstallResult 'CloudPrinter' 'OK' ('Registrada via /ga: ' + $targetShare)
    } else {
        Write-InfoLog ('  [AVISO] Falhou auto-install de ' + $printerUnc + ($(if ($addErr) { ' (' + $addErr + ')' } else { '' }))) Yellow
        Start-Process -FilePath 'explorer.exe' -ArgumentList $PrinterServer
        Add-InstallResult 'CloudPrinter' 'AVISO' ('Pasta ' + $PrinterServer + ' aberta')
    }
}

function Test-ChromeIsDefault {
    try {
        $http  = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice' -ErrorAction SilentlyContinue).ProgId
        $https = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' -ErrorAction SilentlyContinue).ProgId
        return ($http -eq 'ChromeHTML' -and $https -eq 'ChromeHTML')
    } catch { return $false }
}

function Set-DefaultAppAssociationsForNewUsers {
    $expXml = Join-Path $env:TEMP ('assoc_exp_' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.xml')
    $impXml = Join-Path $env:TEMP ('assoc_imp_' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.xml')
    try {
        & dism.exe /Online /Export-DefaultAppAssociations:"$expXml" >$null 2>&1
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $expXml)) { return $false }
        [xml]$doc = [IO.File]::ReadAllText($expXml, [Text.UTF8Encoding]::new($false))
        $root = $doc.DefaultAssociations; if ($null -eq $root) { return $false }
        foreach ($id in @('.htm', '.html', 'http', 'https')) {
            $node = $root.SelectSingleNode('Association[@Identifier="' + $id + '"]')
            if ($null -eq $node) {
                $node = $doc.CreateElement('Association'); $node.SetAttribute('Identifier', $id); [void]$root.AppendChild($node)
            }
            $node.SetAttribute('ProgId', 'ChromeHTML'); $node.SetAttribute('ApplicationName', 'Google Chrome')
        }
        $settings = New-Object System.Xml.XmlWriterSettings
        $settings.Encoding = New-Object System.Text.UTF8Encoding($false); $settings.Indent = $true
        $w = [System.Xml.XmlWriter]::Create($impXml, $settings)
        try { $doc.Save($w) } finally { $w.Close() }
        & dism.exe /Online /Import-DefaultAppAssociations:"$impXml" >$null 2>&1
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
    finally {
        if (Test-Path -LiteralPath $expXml) { Remove-Item -LiteralPath $expXml -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $impXml) { Remove-Item -LiteralPath $impXml -Force -ErrorAction SilentlyContinue }
    }
}

function Invoke-ClickChromeSetDefaultButton {
    try {
        Add-Type -AssemblyName UIAutomationClient -ErrorAction Stop
        Add-Type -AssemblyName UIAutomationTypes -ErrorAction Stop
        $regKey = 'registeredAppMachine=Google%20Chrome'
        if ($null -eq (Get-ItemProperty -Path 'HKLM:\SOFTWARE\RegisteredApplications' -Name 'Google Chrome' -ErrorAction SilentlyContinue)) {
            if ($null -ne (Get-ItemProperty -Path 'HKCU:\SOFTWARE\RegisteredApplications' -Name 'Google Chrome' -ErrorAction SilentlyContinue)) { $regKey = 'registeredAppUser=Google%20Chrome' }
        }
        Start-Process -FilePath ('ms-settings:defaultapps?' + $regKey)
        $root = [System.Windows.Automation.AutomationElement]::RootElement
        $winCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ClassNameProperty, 'ApplicationFrameWindow')
        $btnCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)
        $settingsWin = $null; $clicked = $false; $deadline = (Get-Date).AddSeconds(12)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 500
            foreach ($w in $root.FindAll([System.Windows.Automation.TreeScope]::Children, $winCond)) {
                if ($w.Current.Name -match '^(Configura|Settings)') {
                    $settingsWin = $w
                    $candidates = @()
                    foreach ($b in $w.FindAll([System.Windows.Automation.TreeScope]::Descendants, $btnCond)) {
                        if ($b.Current.IsEnabled -and ([string]$b.Current.Name) -match '(?i)^(definir padr[a\u00e3]o|definir como padr[a\u00e3]o|set default|make default)$') {
                            $candidates += [PSCustomObject]@{ Element = $b; Top = $b.Current.BoundingRectangle.Top }
                        }
                    }
                    if ($candidates.Count -gt 0) {
                        $topBtn = ($candidates | Sort-Object Top | Select-Object -First 1).Element
                        $topBtn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
                        $clicked = $true; break
                    }
                }
            }
            if ($clicked) { break }
        }
        if ($clicked) {
            Start-Sleep -Milliseconds 1500
            $okNow = Test-ChromeIsDefault
            if ($okNow -and $null -ne $settingsWin) {
                try { $settingsWin.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close() } catch {}
            }
            return $okNow
        }
        return $false
    } catch { return $false }
}

function Find-ChromeExe {
    foreach ($c in @(
        (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
        (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
    )) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c)) { return $c }
    }
    return $null
}

function Invoke-SetupWizard {
    param([object]$UserObj)
    $script:InstallResults.Clear()
    $script:InstallLogLines.Clear()

    $hasSheetApps = ($null -ne $UserObj -and $UserObj.Source -eq 'Planilha' -and $UserObj.ColsCount -ge 21)
    $doBeyond  = if ($hasSheetApps) { Test-ColumnYes $UserObj.BeyondTrust } else { $true }
    $doOffice  = if ($hasSheetApps) { Test-ColumnYes $UserObj.PacoteOffice } else { $true }
    $doVisio   = $false
    $doProject = $false
    $doPrinter = $doOffice
    $doChrome  = $true

    Show-InstallBanner
    if ($hasSheetApps) {
        $btInfo  = if ($UserObj.BeyondTrust)  { '"' + $UserObj.BeyondTrust + '"' }  else { 'vazio' }
        $offInfo = if ($UserObj.PacoteOffice) { '"' + $UserObj.PacoteOffice + '"' } else { 'vazio' }
        Write-VtOrColor (Get-BoxTop 'Plano de instalacao (lido da planilha)' 74 'Cyan' 'Cyan') Cyan
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doBeyond)  { 'SIM' } else { 'NAO' })) + '] BeyondTrust            (planilha: ' + (Cut-Text $btInfo 22) + ')') 74 'Cyan') White
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doOffice)  { 'SIM' } else { 'NAO' })) + '] Office 2013 Standard   (planilha: ' + (Cut-Text $offInfo 22) + ')') 74 'Cyan') White
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doVisio)   { 'SIM' } else { 'NAO' })) + '] Visio Standard 2013    (extra)') 74 'Cyan') Gray
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doProject) { 'SIM' } else { 'NAO' })) + '] Project Standard 2013  (extra)') 74 'Cyan') Gray
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doPrinter) { 'SIM' } else { 'NAO' })) + '] CloudPrinter           (automatica)') 74 'Cyan') White
        Write-VtOrColor (Get-BoxLine ('  [' + ($(if ($doChrome)  { 'SIM' } else { 'NAO' })) + '] Google Chrome padrao   (automatico)') 74 'Cyan') White
        Write-VtOrColor (Get-BoxBot 74 'Cyan') Cyan
        Write-Host ''
        $go = (Read-Host '  ENTER para iniciar tudo, [E] para editar itens, ou [P] para pular').Trim()
        if ($go -match '^(?i)p') { return $false }
        if ($go -match '^(?i)e') {
            Write-Host ''
            $doBeyond  = Read-YesNo 'Instalar BeyondTrust?' $doBeyond
            $doOffice  = Read-YesNo 'Instalar Pacote Office 2013 Standard (64 bits)?' $doOffice
            $doVisio   = Read-YesNo 'Instalar Visio Standard 2013?' $doVisio
            $doProject = Read-YesNo 'Instalar Project Standard 2013?' $doProject
            $doPrinter = Read-YesNo ('Configurar CloudPrinter (' + $PrinterServer + ')?') $doPrinter
            $doChrome  = Read-YesNo 'Definir Google Chrome como navegador padrao?' $doChrome
        }
    } else {
        Write-Host '  --- Selecao manual dos aplicativos ---' -ForegroundColor Cyan
        $doBeyond  = Read-YesNo 'Instalar BeyondTrust?' $true
        $doOffice  = Read-YesNo 'Instalar Pacote Office 2013 Standard (64 bits)?' $true
        $doVisio   = Read-YesNo 'Instalar Visio Standard 2013?' $false
        $doProject = Read-YesNo 'Instalar Project Standard 2013?' $false
        $doPrinter = Read-YesNo ('Configurar CloudPrinter (' + $PrinterServer + ')?') $doOffice
        $doChrome  = Read-YesNo 'Definir Google Chrome como navegador padrao?' $true
    }

    $steps = New-Object 'System.Collections.Generic.List[string]'
    if ($doBeyond)  { $steps.Add('BEYOND_COPY') | Out-Null; $steps.Add('BEYOND_INSTALL') | Out-Null }
    if ($doOffice)  { $steps.Add('OFFICE') | Out-Null }
    if ($doVisio)   { $steps.Add('VISIO') | Out-Null }
    if ($doProject) { $steps.Add('PROJECT') | Out-Null }
    if ($doPrinter) { $steps.Add('PRINTER') | Out-Null }
    if ($doChrome)  { $steps.Add('CHROME') | Out-Null }
    if ($steps.Count -eq 0) { Write-Host '  Nenhum app selecionado.' -ForegroundColor Yellow; Start-Sleep -Milliseconds 800; return $false }

    if ($doBeyond -or $doOffice -or $doVisio -or $doProject) {
        Write-Host ''
        Write-Host '  --- Acesso a rede ---' -ForegroundColor Cyan
        if (-not (Request-NetworkLoginOnce -TargetRoot $NetworkRoot -CheckPath $NetworkCheckPath)) {
            Write-Host ('  [ERRO] Nao foi possivel acessar ' + $NetworkRoot + '. Verifique VPN/cabo/credenciais.') -ForegroundColor Red
            Add-InstallResult 'Acesso WDS' 'FALHOU' ('Nao conectou em ' + $NetworkRoot)
            [void](Read-Host '  Pressione Enter para continuar')
            return $false
        }
    }

    $totalSteps = $steps.Count; $currentStep = 0
    $beyondLocalDir = Join-Path (Join-Path $env:USERPROFILE 'Downloads') 'Agente Beyond 0909'

    try {
        foreach ($step in $steps) {
            $currentStep++
            $pct = [int][Math]::Round((($currentStep - 1) / $totalSteps) * 100)
            switch ($step) {
                'BEYOND_COPY' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Copiando BeyondTrust')
                    if (-not (Test-Path -LiteralPath $BeyondSourceDir)) {
                        Write-InfoLog ('  [ERRO] Pasta nao encontrada: ' + $BeyondSourceDir) Red
                        Add-InstallResult 'BeyondTrust (copia)' 'FALHOU' 'Pasta de rede nao encontrada'
                        continue
                    }
                    New-Item -ItemType Directory -Path $beyondLocalDir -Force | Out-Null
                    Write-InfoLog '  Copiando com robocopy (/MT:8)...' Cyan
                    & robocopy.exe $BeyondSourceDir $beyondLocalDir /E /MT:8 /R:3 /W:2 /NFL /NDL /NJH /NJS /NP | Out-Null
                    $rc = $LASTEXITCODE
                    if ($rc -lt 8) {
                        Write-InfoLog ('  [OK] Pasta copiada (codigo ' + $rc + ').') Green
                        Add-InstallResult 'BeyondTrust (copia)' 'OK' 'Copiado para Downloads'
                    } else {
                        Write-InfoLog ('  [ERRO] Robocopy falhou (codigo ' + $rc + ').') Red
                        Add-InstallResult 'BeyondTrust (copia)' 'FALHOU' ('Robocopy codigo ' + $rc)
                    }
                }
                'BEYOND_INSTALL' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Instalando BeyondTrust')
                    $msi1 = Join-Path $beyondLocalDir 'PrivilegeManagementForWindows_x64.msi'
                    $msi2 = Join-Path $beyondLocalDir 'PrivilegeManagementConsoleAdapter_x64.msi'
                    if (-not (Test-Path -LiteralPath $msi1) -or -not (Test-Path -LiteralPath $msi2)) {
                        Write-InfoLog '  [ERRO] Instaladores .msi do BeyondTrust nao encontrados.' Red
                        Add-InstallResult 'BeyondTrust' 'FALHOU' 'Arquivos .msi ausentes'
                        continue
                    }
                    $btParams = Get-BeyondTrustParamsFromFile -Folder $beyondLocalDir
                    if ($btParams.FoundFile) { Write-InfoLog ('  [OK] Parametros lidos de ' + $btParams.FoundFile) Green }
                    else { Write-InfoLog '  [AVISO] procedimento.txt nao encontrado. Informe manualmente:' Yellow }
                    if (-not $btParams.TenantId)        { $btParams.TenantId        = (Read-Host '  TENANTID').Trim() }
                    if (-not $btParams.InstallationId)  { $btParams.InstallationId  = (Read-Host '  INSTALLATIONID').Trim() }
                    if (-not $btParams.InstallationKey) { $btParams.InstallationKey = (Read-Host '  INSTALLATIONKEY').Trim() }
                    if (-not $btParams.ServiceUri)      { $btParams.ServiceUri      = (Read-Host '  SERVICEURI').Trim() }
                    if (-not $btParams.GroupId)         { $btParams.GroupId         = (Read-Host '  GROUPID').Trim() }

                    $args1 = '/i "' + $msi1 + '" IC3MODE=' + $btParams.Ic3Mode + ' /qn /norestart /L*v "' + (Join-Path $env:TEMP 'bt_pm_install.log') + '"'
                    $r1 = Invoke-InstallerWithRetry -Label 'BeyondTrust PM' -FilePath 'msiexec.exe' -ArgumentList $args1 -WorkingDirectory $beyondLocalDir
                    if ($r1 -eq 'OK' -or $r1 -eq 'REBOOT') {
                        $args2 = '/i "' + $msi2 + '" TENANTID="' + $btParams.TenantId + '" INSTALLATIONID="' + $btParams.InstallationId + '" INSTALLATIONKEY="' + $btParams.InstallationKey + '" SERVICEURI="' + $btParams.ServiceUri + '" GROUPID="' + $btParams.GroupId + '" /qn /norestart /L*v "' + (Join-Path $env:TEMP 'bt_adapter_install.log') + '"'
                        $r2 = Invoke-InstallerWithRetry -Label 'BeyondTrust Adapter' -FilePath 'msiexec.exe' -ArgumentList $args2 -WorkingDirectory $beyondLocalDir
                        Add-InstallResult 'BeyondTrust' $r2 ('PM: ' + $r1 + ' | Adapter: ' + $r2)
                    } else {
                        Add-InstallResult 'BeyondTrust' $r1 ('Falha no PM (' + $r1 + ')')
                    }
                }
                'OFFICE' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Office 2013 Standard')
                    $res = Invoke-OfficeProductSilent -Label 'Office 2013' -SetupExePath $OfficeSetupExe -DefaultProductId 'Standard' -HintPattern '(?i)standard'
                    Add-InstallResult 'Office 2013 Standard' $res $res
                }
                'VISIO' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Visio Standard 2013')
                    $res = Invoke-OfficeProductSilent -Label 'Visio 2013' -SetupExePath $VisioSetupExe -DefaultProductId 'VisStd' -HintPattern '(?i)visstd|visio'
                    Add-InstallResult 'Visio Standard 2013' $res $res
                }
                'PROJECT' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Project Standard 2013')
                    $res = Invoke-OfficeProductSilent -Label 'Project 2013' -SetupExePath $ProjectSetupExe -DefaultProductId 'PrjStd' -HintPattern '(?i)prjstd|project'
                    Add-InstallResult 'Project Standard 2013' $res $res
                }
                'PRINTER' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') CloudPrinter')
                    Install-CloudPrinterAuto
                }
                'CHROME' {
                    Show-InstallBanner -Percent $pct -StepLabel ('(' + $currentStep + '/' + $totalSteps + ') Google Chrome padrao')
                    if ($null -eq (Find-ChromeExe)) {
                        Write-InfoLog '  [AVISO] Google Chrome nao encontrado.' Yellow
                        Add-InstallResult 'Google Chrome padrao' 'AVISO' 'Chrome nao instalado'
                        continue
                    }
                    $dismOk = Set-DefaultAppAssociationsForNewUsers
                    if (Test-ChromeIsDefault) {
                        Write-InfoLog '  [OK] Chrome JA e navegador padrao.' Green
                        Add-InstallResult 'Google Chrome padrao' 'OK' ($(if ($dismOk) { 'Usuario atual + novos usuarios' } else { 'Usuario atual' }))
                    } else {
                        $autoOk = Invoke-ClickChromeSetDefaultButton
                        if ($autoOk) {
                            Write-InfoLog '  [OK] Chrome definido automaticamente!' Green
                            Add-InstallResult 'Google Chrome padrao' 'OK' ($(if ($dismOk) { 'Auto-clique + DISM' } else { 'Definido automaticamente' }))
                        } else {
                            Write-InfoLog '  [AVISO] Confirme clicando em "Definir padrao" na janela aberta.' Yellow
                            Add-InstallResult 'Google Chrome padrao' 'AVISO' ($(if ($dismOk) { 'DISM OK; confirme janela' } else { 'Confirme na janela aberta' }))
                        }
                    }
                }
            }
        }
    } finally {
        foreach ($sh in $script:MountedShares) { & net.exe use $sh /delete /y >$null 2>&1 }
        $script:MountedShares.Clear()
        $script:NetSecurePass = $null; $script:NetUser = $null
    }

    Show-InstallBanner -Percent 100 -StepLabel 'Instalacoes concluidas!'
    Write-VtOrColor (Get-BoxTop 'Resumo das instalacoes' 74 'Border' 'White') Cyan
    foreach ($res in $script:InstallResults) {
        $col = if ($res.Status -in @('OK', 'REBOOT')) { 'Green' } elseif ($res.Status -in @('AVISO', 'CANCELADO')) { 'Yellow' } else { 'Red' }
        $ln = '  [' + (ConvertTo-Ansi ($res.Status.PadRight(9)) $col -Bold) + '] ' + (Cut-Text $res.Task 24).PadRight(24) + ' ' + (Cut-Text $res.Detail 32)
        Write-VtOrColor (Get-BoxLine $ln 74) Gray
    }
    Write-VtOrColor (Get-BoxBot 74) DarkGray
    Write-Host ''
    return $true
}

# ==============================================================================
# 5. FLUXO PRINCIPAL (VERIFICAR -> DIVERGENCIA -> INSTALAR -> CHECKLIST -> FIM)
# ==============================================================================
$currentUserInfo = Request-UserInfo -AutoAcceptClipboard $true
$currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck

while ($true) {
    $gate = Confirm-DivergenceIfNeeded -UserObj $currentUserInfo -CheckObj $currentCheck
    if ($gate -eq 'ABORT') {
        Write-Host ''
        Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Processo encerrado por divergencia (nao confirmado).' 'Red')) Red
        [void](Read-Host '  Pressione Enter para sair')
        exit 2
    } elseif ($gate -eq 'CHANGE_USER') {
        $currentUserInfo = Request-UserInfo -AutoAcceptClipboard $false
        $currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
        Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck
        continue
    }
    break
}

$runInstall   = $false
$runChecklist = $false
$statusMsg    = if ($script:DivergenceOverrideNote) { 'Divergencia confirmada manualmente. Confira tudo com atencao!' } else { '' }

while ($true) {
    Show-Dashboard -UserObj $currentUserInfo -CheckObj $currentCheck -StatusMessage $statusMsg
    $statusMsg = ''
    $choice = Read-Host '  Opcao (Enter/I = Instalar + Checklist)'
    if ([string]::IsNullOrWhiteSpace($choice) -or $choice -match '^(?i)(i|inst|instalar)$') {
        $runInstall = $true; $runChecklist = $true; break
    } elseif ($choice -match '^(?i)(c|check|checklist)$') {
        $runChecklist = $true; break
    } elseif ($choice -match '^(?i)(x|q|n|sair)$') {
        break
    } elseif ($choice -match '^(?i)(l|log|ver)$') {
        Show-ReportViewer -CheckObj $currentCheck
    } elseif ($choice -match '^(?i)(s|sim|y|salvar)$') {
        $statusMsg = Save-ReportTxt
    } elseif ($choice -match '^(?i)(u|usr|usuario|trocar)$') {
        $abortSwitch = $false
        while ($true) {
            $currentUserInfo = Request-UserInfo -AutoAcceptClipboard $false
            $currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
            $script:DivergenceOverrideNote = ''
            $script:ChecklistResults.Clear()
            Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck
            $gate2 = Confirm-DivergenceIfNeeded -UserObj $currentUserInfo -CheckObj $currentCheck
            if ($gate2 -eq 'ABORT') { $abortSwitch = $true; break }
            elseif ($gate2 -eq 'CHANGE_USER') { continue }
            break
        }
        if ($abortSwitch) {
            Write-Host ''
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Processo encerrado por divergencia (nao confirmado).' 'Red')) Red
            [void](Read-Host '  Pressione Enter para sair')
            exit 2
        } elseif ($script:DivergenceOverrideNote) {
            $statusMsg = 'Divergencia confirmada manualmente!'
        }
    } else {
        $statusMsg = 'Opcao invalida. Use Enter/I, C, L, S, U ou Q.'
    }
}

if ($runInstall) {
    [void](Invoke-SetupWizard -UserObj $currentUserInfo)
    Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck
    if ($runChecklist) {
        $goChk = (Read-Host '  Pressione ENTER para abrir o Checklist Humano (Field) ou [P] para pular').Trim()
        if ($goChk -match '^(?i)p') { $runChecklist = $false }
    }
}

if ($runChecklist) {
    $doneItems = @(Show-FieldChecklistWindow -UserObj $currentUserInfo -CheckObj $currentCheck)
    $okCount = @($doneItems | Where-Object { $_.Checked }).Count
    try { Clear-Host } catch {}
    Write-Host ''
    Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  -  Processo Finalizado') -FallbackColor Cyan -Bold
    Write-Host ''
    Write-VtOrColor (Get-BoxTop 'Resumo final do atendimento' 74 'Border' 'White') Cyan
    Write-VtOrColor (Get-BoxLine ('  Host / Serial     : ' + $hostname + '  |  ' + $serial) 74) Gray
    Write-VtOrColor (Get-BoxLine ('  Veredito          : ' + $(if ($script:DivergenceOverrideNote) { 'DIVERGENCIA CONFIRMADA MANUALMENTE' } else { $currentCheck.Status })) 74) White
    if ($script:InstallResults.Count -gt 0) {
        $instOk = @($script:InstallResults | Where-Object { $_.Status -in @('OK','REBOOT') }).Count
        Write-VtOrColor (Get-BoxLine ('  Instalacoes       : ' + $instOk + ' / ' + $script:InstallResults.Count + ' concluidas') 74) Gray
    }
    if ($doneItems.Count -gt 0) {
        Write-VtOrColor (Get-BoxLine ('  Checklist Field   : ' + $okCount + ' / ' + $doneItems.Count + ' apps verificados') 74) Gray
    } else {
        Write-VtOrColor (Get-BoxLine '  Checklist Field   : nenhum app executado para instalar' 74) Gray
    }
    Write-VtOrColor (Get-BoxBot 74) DarkGray
    Write-Host ''
}

if ($runInstall -or $runChecklist) {
    $saveEnd = (Read-Host '  Salvar relatorio completo (.txt) na Area de Trabalho? [S/N]').Trim()
    if ($saveEnd -match '^(?i)(s|sim|y|yes)$') {
        Write-VtOrColor ('  ' + (ConvertTo-Ansi (Save-ReportTxt) 'Green')) Green
    }
    if ($script:NeedsReboot) {
        Write-Host ''
        Write-Host '  [INFO] Alguns instaladores solicitaram reinicializacao para concluir.' -ForegroundColor Yellow
    }
    Write-Host ''
    if (Read-YesNo 'Deseja reiniciar o computador agora?' $script:NeedsReboot) {
        Write-Host '  Reiniciando em 15 segundos... (para cancelar: shutdown /a)' -ForegroundColor Yellow
        & shutdown.exe /r /t 15 /c 'Reiniciando para aplicar configuracoes do Refresh TOTVS.'
    } else {
        [void](Read-Host '  Pressione Enter para sair')
    }
}

exit 0