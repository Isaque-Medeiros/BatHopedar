@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>&1
title BATFASTDB4 - Verificador Cloud (25H2) vs Normal (26H2)

set "BAT_SELF=%~f0"
set "TMP_PS1=%TEMP%\verificador_batfastdb4_%RANDOM%_%RANDOM%.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:BAT_SELF,[Text.UTF8Encoding]::new($false)); $m='::' + ' __PS1_PAYLOAD_START__'; $i=$c.LastIndexOf($m); if($i -lt 0){Write-Error 'Marcador interno nao encontrado.'; exit 1}; $s=$c.Substring($i+$m.Length); [IO.File]::WriteAllText($env:TMP_PS1,$s,[Text.UTF8Encoding]::new($true))"

if errorlevel 1 (
    echo.
    echo [ERRO] Nao foi possivel preparar o verificador neste computador.
    pause
    exit /b 1
)

:: -STA garante leitura confiavel da Area de Transferencia (Ctrl+C da planilha)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%TMP_PS1%"
set "EXIT_CODE=%ERRORLEVEL%"

if exist "%TMP_PS1%" del /q "%TMP_PS1%" >nul 2>&1

exit /b %EXIT_CODE%

:: __PS1_PAYLOAD_START__
# ==============================================================================
# BATFASTDB4 - Verificador de Maquina Windows (Cloud 25H2 vs Normal 26H2)
# Compara automaticamente com o usuario (planilha Ctrl+C ou Cloud/Normal)
# Visual estilo Gemini CLI | PowerShell 5.1 | Somente leitura | Sem alteracoes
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

# ==============================================================================
# MOTOR VISUAL ESTILO GEMINI CLI (ASCII PURO -> ZERO MOJIBAKE + TRUECOLOR ANSI)
# ==============================================================================
$script:G_TL    = [string][char]0x256D  # rounded top-left
$script:G_TR    = [string][char]0x256E  # rounded top-right
$script:G_BR    = [string][char]0x256F  # rounded bottom-right
$script:G_BL    = [string][char]0x2570  # rounded bottom-left
$script:G_H     = [string][char]0x2500  # horizontal line
$script:G_V     = [string][char]0x2502  # vertical line
$script:G_FULL  = [string][char]0x2588  # full block
$script:G_LIGHT = [string][char]0x2591  # light shade
$script:G_DOT_F = [string][char]0x25CF  # filled circle
$script:G_DOT_E = [string][char]0x25CB  # empty circle
$script:G_OK    = [string][char]0x2713  # check mark
$script:G_FAIL  = [string][char]0x2717  # cross mark
$script:G_STAR  = [string][char]0x2726  # four-point sparkle
$script:G_PLAY  = [string][char]0x25B6  # right triangle
$script:G_MID   = [string][char]0x00B7  # middle dot
$script:G_CROSS = [string][char]0x253C  # cross
$script:G_UB    = [string][char]0x2580  # upper half block
$script:G_LB    = [string][char]0x2584  # lower half block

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
    Blue    = "$($script:ESC)[38;2;71;150;227m"
    Purple  = "$($script:ESC)[38;2;142;120;214m"
    Pink    = "$($script:ESC)[38;2;195;103;127m"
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
    param(
        [string]$Text,
        [string]$Fg = '',
        [string]$Bg = '',
        [switch]$Bold
    )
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
    param(
        [string]$Text,
        [ConsoleColor]$FallbackColor = [ConsoleColor]::Cyan,
        [switch]$Bold
    )
    if (-not $script:UseVt -or [string]::IsNullOrEmpty($Text)) {
        Write-Host $Text -ForegroundColor $FallbackColor
        return
    }
    $len = [Math]::Max(1, $Text.Length - 1)
    $sb = New-Object 'System.Text.StringBuilder'
    if ($Bold) { [void]$sb.Append($script:Palette.Bold) }
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        if ($ch -eq ' ') {
            [void]$sb.Append(' ')
            continue
        }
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
    $F = $script:G_FULL
    $U = $script:G_UB
    $L = $script:G_LB
    $S = $script:G_STAR
    $C = $script:G_CROSS
    $H = $script:G_H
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
        $raw = $script:G_TL + ($script:G_H * $inner) + $script:G_TR
        return (ConvertTo-Ansi $raw $BorderKey)
    }
    $t = ' ' + $Title + ' '
    $rem = [Math]::Max(0, $inner - 1 - $t.Length)
    $left  = ConvertTo-Ansi ($script:G_TL + $script:G_H) $BorderKey
    $mid   = ConvertTo-Ansi $t $TitleKey -Bold
    $right = ConvertTo-Ansi (($script:G_H * $rem) + $script:G_TR) $BorderKey
    return ($left + $mid + $right)
}

function Get-BoxLine {
    param(
        [string]$Content,
        [int]$Width = 74,
        [string]$BorderKey = 'Border',
        [string]$BgKey = ''
    )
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
    $raw = $script:G_BL + ($script:G_H * ($Width - 2)) + $script:G_BR
    return (ConvertTo-Ansi $raw $BorderKey)
}

function Write-VtOrColor {
    param([string]$Line, [ConsoleColor]$FallbackColor = [ConsoleColor]::Gray)
    if ($script:UseVt) {
        Write-Host $Line
    } else {
        Write-Host ($Line -replace '\x1b\[[0-9;]*m', '') -ForegroundColor $FallbackColor
    }
}

function Get-MeterBar {
    param([int]$Current, [int]$Max, [int]$BarLen = 16, [string]$FillKey = 'Cyan', [string]$EmptyKey = 'Muted')
    $safeMax = [Math]::Max(1, $Max)
    $filled = [int][Math]::Round(([Math]::Min($safeMax, [Math]::Max(0, $Current)) / [double]$safeMax) * $BarLen)
    $empty = $BarLen - $filled
    $fStr = ConvertTo-Ansi ($script:G_FULL * $filled) $FillKey
    $eStr = ConvertTo-Ansi ($script:G_LIGHT * $empty) $EmptyKey
    return ($fStr + $eStr)
}

function Show-LogoHeader {
    try { Clear-Host } catch {}
    Write-Host ''
    foreach ($ln in (Get-LogoLines)) {
        Write-GradientLine -Text $ln -FallbackColor Cyan -Bold
    }
    $sub = '   Refresh Verifier ' + $script:G_MID + ' Cloud (25H2) vs Normal (26H2) ' + $script:G_MID + ' Somente leitura'
    Write-VtOrColor (ConvertTo-Ansi $sub 'Muted') DarkGray
    Write-Host ''
}

function Write-ScanStep {
    param([string]$Label, [bool]$Done = $true)
    if ($Done) {
        $icon = ConvertTo-Ansi ('  ' + $script:G_OK + '  ') 'Green' -Bold
        Write-VtOrColor ($icon + (ConvertTo-Ansi $Label 'Text')) Green
    } else {
        $icon = ConvertTo-Ansi ('  ' + $script:G_DOT_F + '  ') 'Cyan' -Bold
        Write-VtOrColor ($icon + (ConvertTo-Ansi $Label 'Muted')) Cyan
    }
}

# ==============================================================================
# UTILITARIOS FORENSES E DE RELATORIO
# ==============================================================================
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
            if (([int]$bytes[0] -band 1) -eq 1) {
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

# ==============================================================================
# LEITURA DA PLANILHA DO USUARIO (CLIPBOARD TSV + FALLBACK HTML)
# ==============================================================================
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
                if (($i + 1) -lt $len -and $RawText[$i + 1] -eq '"') {
                    [void]$sb.Append('"')
                    $i++
                } else {
                    $inQuotes = $false
                }
            } else {
                [void]$sb.Append($ch)
            }
        } else {
            if ($ch -eq '"' -and $sb.Length -eq 0) {
                $inQuotes = $true
            } elseif ($ch -eq "`t") {
                $currentRow.Add($sb.ToString()) | Out-Null
                [void]$sb.Clear()
            } elseif ($ch -eq "`r") {
                if (($i + 1) -lt $len -and $RawText[$i + 1] -eq "`n") { $i++ }
                $currentRow.Add($sb.ToString()) | Out-Null
                [void]$sb.Clear()
                $hasAny = $false
                foreach ($cell in $currentRow) { if (-not [string]::IsNullOrWhiteSpace($cell)) { $hasAny = $true; break } }
                if ($hasAny) { $rows.Add($currentRow.ToArray()) | Out-Null }
                $currentRow = New-Object 'System.Collections.Generic.List[string]'
            } elseif ($ch -eq "`n") {
                $currentRow.Add($sb.ToString()) | Out-Null
                [void]$sb.Clear()
                $hasAny = $false
                foreach ($cell in $currentRow) { if (-not [string]::IsNullOrWhiteSpace($cell)) { $hasAny = $true; break } }
                if ($hasAny) { $rows.Add($currentRow.ToArray()) | Out-Null }
                $currentRow = New-Object 'System.Collections.Generic.List[string]'
            } else {
                [void]$sb.Append($ch)
            }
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

    $tsvRows = @(Split-TsvRows -RawText $plain)
    $bestRow = $null
    if ($tsvRows.Count -gt 0) {
        $valid = @($tsvRows | Where-Object { $_.Count -ge 16 })
        if ($valid.Count -ge 1) { $bestRow = $valid[$valid.Count - 1] }
    }
    if ($null -eq $bestRow) {
        $htmlRows = @(Get-ClipboardHtmlRows)
        $validHtml = @($htmlRows | Where-Object { $_.Count -ge 16 })
        if ($validHtml.Count -ge 1) { $bestRow = $validHtml[$validHtml.Count - 1] }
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
    $expected       = Get-UserProfileFromText -PadraoRaw $padrao

    return [PSCustomObject]@{
        Source         = 'Planilha'
        Nome           = $nome
        Email          = $email
        Padrao         = $padrao
        Modelo         = $modelo
        SeriePlanilha  = $seriePlanilha
        Patrimonio     = $patrimonio
        BeyondTrust    = $beyondTrust
        PacoteOffice   = $pacoteOffice
        WebAgent       = $webAgent
        FieldResp      = $fieldResp
        ExpectedType   = $expected
        ColsCount      = $bestRow.Count
    }
}

function Request-UserInfo {
    param([bool]$AutoAcceptClipboard = $true)
    $user = $null

    if ($AutoAcceptClipboard) {
        $autoClip = Get-SpreadsheetUserFromClipboard
        if ($null -ne $autoClip) {
            $user = $autoClip
        }
    }

    if ($null -eq $user) {
        Show-LogoHeader
        Write-VtOrColor (Get-BoxTop 'Comparar com dados do usuario' 74 'Border' 'Cyan') Cyan
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi 'Opcao 1:' 'White' -Bold) + ' Copie a linha da planilha ' + (ConvertTo-Ansi '(Ctrl+C)' 'Cyan') + ' e aperte ' + (ConvertTo-Ansi '[ENTER]' 'Cyan')) 74) Gray
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi 'Opcao 2:' 'White' -Bold) + ' Escolha rapido:  ' + (ConvertTo-Ansi '[C]' 'Cyan' -Bold) + ' Cloud   ' + (ConvertTo-Ansi '[N]' 'Green' -Bold) + ' Normal   ' + (ConvertTo-Ansi '[S]' 'Muted') + ' So maquina') 74) Gray
        Write-VtOrColor (Get-BoxBot 74) DarkGray
        Write-Host ''
        $ans = (Read-Host '  Escolha (ENTER = ler planilha, C, N ou S)').Trim()

        if ($ans -match '^(?i)c(loud)?$') {
            return [PSCustomObject]@{
                Source = 'Manual'; Nome = 'Nao informado'; Email = 'N/D'; Padrao = 'Cloud'
                Modelo = 'N/D'; SeriePlanilha = ''; Patrimonio = 'N/D'; ExpectedType = 'CLOUD'; ColsCount = 0
            }
        } elseif ($ans -match '^(?i)n(ormal)?$') {
            return [PSCustomObject]@{
                Source = 'Manual'; Nome = 'Nao informado'; Email = 'N/D'; Padrao = 'Normal'
                Modelo = 'N/D'; SeriePlanilha = ''; Patrimonio = 'N/D'; ExpectedType = 'NORMAL'; ColsCount = 0
            }
        } elseif ($ans -match '^(?i)s(o)?$') {
            return [PSCustomObject]@{
                Source = 'Consulta'; Nome = '-'; Email = '-'; Padrao = '-'
                Modelo = '-'; SeriePlanilha = ''; Patrimonio = '-'; ExpectedType = 'NAO_INFORMADO'; ColsCount = 0
            }
        } else {
            $clipNow = Get-SpreadsheetUserFromClipboard
            if ($null -ne $clipNow) {
                $user = $clipNow
            } else {
                return [PSCustomObject]@{
                    Source = 'Consulta'; Nome = '-'; Email = '-'; Padrao = '-'
                    Modelo = '-'; SeriePlanilha = ''; Patrimonio = '-'; ExpectedType = 'NAO_INFORMADO'; ColsCount = 0
                }
            }
        }
    }

    # Se a coluna "Padrao" da planilha nao deixar claro se e Cloud ou Normal, pergunta 1 tecla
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
# INICIO DA COLETA (COM CHECKLIST ESTILO GEMINI CLI)
# ==============================================================================
Show-LogoHeader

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
Write-ScanStep 'Identidade da maquina, BIOS e vinculo AD/Entra ID' $true

# 2. VERSAO ATUAL DO WINDOWS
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
        $pattern = '(?i)(Enablement[-_]Package|(24H2|25H2|26H2)Enablement|Ge2[456]H2.*Enablement|KB5043080|KB5054156|KB5065789|KB5071417|KB5072033|KB5074109|KB5121794)'
        foreach ($n in $pkgRoot.GetSubKeyNames()) {
            if ($n -match $pattern) {
                $sub = $pkgRoot.OpenSubKey($n)
                if ($null -eq $sub) { continue }
                try {
                    $st = $sub.GetValue('CurrentState')
                    $ih = $sub.GetValue('InstallTimeHigh')
                    $il = $sub.GetValue('InstallTimeLow')
                    $it = Convert-FileTimeDwords -High $ih -Low $il
                    $tag = 'Enablement'
                    if ($n -match '(?i)(26H2|KB5121794)') { $tag = '26H2' }
                    elseif ($n -match '(?i)(25H2|KB5054156)') { $tag = '25H2' }
                    elseif ($n -match '(?i)(24H2)') { $tag = '24H2' }
                    $cbsPackages.Add([PSCustomObject]@{
                        Name        = $n
                        Tag         = $tag
                        StateCode   = if ($null -ne $st) { [int]$st } else { -1 }
                        StateLabel  = Get-CbsStateLabel $st
                        InstallTime = $it
                    }) | Out-Null
                } finally { $sub.Close() }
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
Write-ScanStep 'Analise forense (Source OS / CBS eKB / Windows Update / Disco)' $true

# 7. INVENTARIO DE APLICATIVOS (WIN32 + APPX RELEVANTES)
$appsMap = @{}
$uninstallRoots = @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x64' },
    @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-x86' },
    @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Source = 'Win32-User' }
)
foreach ($ur in $uninstallRoots) {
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
        if ($ax.IsFramework) { continue }
        if ([string]$ax.SignatureKind -eq 'System') { continue }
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
        $lookup = $p.Name.ToLowerInvariant()
        $status = if ($loc.Map.ContainsKey($lookup)) { $loc.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{ Name = $p.Name; Status = $status; Scope = $loc.Scope; Command = ([string]$p.Value).Trim() }) | Out-Null
    }
}
$startupFolders = @(
    @{ Path = [Environment]::GetFolderPath('Startup'); Scope = 'Pasta Usuario'; Map = $approvedHkcuFolder },
    @{ Path = [Environment]::GetFolderPath('CommonStartup'); Scope = 'Pasta Todos'; Map = $approvedHklmFolder }
)
foreach ($sf in $startupFolders) {
    if ([string]::IsNullOrWhiteSpace($sf.Path) -or -not (Test-Path $sf.Path)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $sf.Path -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) {
        $lookup = $f.Name.ToLowerInvariant()
        $status = if ($sf.Map.ContainsKey($lookup)) { $sf.Map[$lookup] } else { 'ATIVO' }
        $startupItems.Add([PSCustomObject]@{ Name = $f.Name; Status = $status; Scope = $sf.Scope; Command = $f.FullName }) | Out-Null
    }
}
$startupItems = @($startupItems | Sort-Object -Property Scope, Name)
Write-ScanStep ('Inventario (' + $installedApps.Count + ' apps e ' + $startupItems.Count + ' itens de inicializacao)') $true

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
    foreach ($f in @($installedApps | Where-Object { $_.Name -like ('*' + $pat + '*') })) { $normalAppHits.Add($f.Name) | Out-Null }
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
    foreach ($f in @($startupItems | Where-Object { $_.Name -like ('*' + $pat + '*') -or $_.Command -like ('*' + $pat + '*') })) { $normalStartupHits.Add($f.Name) | Out-Null }
}

$cloudHitsTotal   = $cloudAppHits.Count + $cloudStartupHits.Count
$cloudChecksTotal = [Math]::Max(1, $cloudAppResults.Count + $cloudStartupResults.Count)
$normalHitsTotal  = $normalAppHits.Count + $normalStartupHits.Count

# 10. AVALIACAO DOS SINAIS FORENSES DA MAQUINA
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
            if (($pkg.InstallTime - $osInstallDate).TotalHours -gt 6) {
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
    if ($we.Title -match '(?i)(26H2|KB5121794)' -and ($we.ResultCode -eq 2 -or $we.ResultCode -eq 3)) {
        if ($null -eq $wu26H2Entry) { $wu26H2Entry = $we }
        $wu26H2Upgrade = $true
    }
}

$policyPinned25H2  = ($policyTargetEnabled -and $policyTargetInfo -eq '25H2')
$hasWindowsOld     = ($null -ne ($foundArtifacts | Where-Object { $_.Label -eq 'C:\Windows.old' } | Select-Object -First 1))
$hasUpgradeEvidence = ($sourceWas25H2 -or $ekb26H2PostInstall -or $wu26H2Upgrade)
$upgradeSignalCount = ([int]$sourceWas25H2) + ([int]$ekb26H2PostInstall) + ([int]$wu26H2Upgrade) + ([int]$policyPinned25H2) + ([int]$hasWindowsOld)

$machineShortType = 'INCERTO'
$machineClass     = 'INCERTO'
$verdictCode      = 'INDETERMINADO'
$verdictTitle     = ''
$verdictSummary   = ''

if ($displayVersion -eq '25H2') {
    $verdictCode = 'CLOUD'
    $machineClass = 'CLOUD'
    $machineShortType = 'CLOUD (25H2)'
    $verdictTitle = 'MAQUINA CLOUD (Windows 11 25H2)'
    $verdictSummary = if ($cloudHitsTotal -gt 0) {
        'Windows 11 25H2 + ' + $cloudHitsTotal + ' indicador(es) exclusivo(s) de Cloud confirmado(s).'
    } else {
        'Windows 11 25H2 (perfil Cloud). Nenhum app extra (Yubico/VirtualBox) detectado.'
    }
} elseif ($displayVersion -eq '26H2') {
    if ($hasUpgradeEvidence -and $cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_ATUALIZADA'
        $machineClass = 'CLOUD'
        $machineShortType = 'CLOUD (25H2->26H2)'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Origem 25H2 via update CONFIRMADA + ' + $cloudHitsTotal + ' indicador(es) Cloud.'
    } elseif ($hasUpgradeEvidence) {
        $verdictCode = 'CLOUD_ATUALIZADA'
        $machineClass = 'CLOUD'
        $machineShortType = 'CLOUD (25H2->26H2)'
        $verdictTitle = 'MAQUINA CLOUD (25H2 -> ATUALIZADA PARA 26H2)'
        $verdictSummary = 'Evidencia concreta de origem 25H2 atualizada para 26H2 pelo update.'
    } elseif ($cloudHitsTotal -gt 0) {
        $verdictCode = 'CLOUD_PELOS_APPS'
        $machineClass = 'CLOUD'
        $machineShortType = 'CLOUD (apps)'
        $verdictTitle = 'MAQUINA CLOUD (26H2 COM APPS EXCLUSIVOS CLOUD)'
        $verdictSummary = 'Sem rastro de upgrade 25H2->26H2, mas com ' + $cloudHitsTotal + ' indicador(es) Cloud.'
    } elseif ($policyPinned25H2) {
        $verdictCode = 'CLOUD_PROVAVEL'
        $machineClass = 'INCERTO'
        $machineShortType = 'CONFERIR (GPO 25H2)'
        $verdictTitle = 'PROVAVEL MAQUINA CLOUD (26H2 COM POLITICA 25H2)'
        $verdictSummary = 'Politica TargetReleaseVersion fixada em 25H2. Confira o log completo.'
    } elseif ($sourceWasOlder) {
        $verdictCode = 'UPGRADE_ANTERIOR'
        $machineClass = 'INCERTO'
        $machineShortType = ('CONFERIR (de ' + $sourceOlderVersion + ')')
        $verdictTitle = ('26H2 ATUALIZADA DE ' + $sourceOlderVersion + ' (CONFERIR)')
        $verdictSummary = ('Source OS indica versao anterior ' + $sourceOlderVersion + '. Valide no log.')
    } else {
        $verdictCode = 'NORMAL'
        $machineClass = 'NORMAL'
        $machineShortType = 'NORMAL (26H2)'
        $verdictTitle = 'MAQUINA NORMAL (Windows 11 26H2 NATIVA)'
        $verdictSummary = 'Windows 11 26H2 nativo, sem vestigios de 25H2 e sem apps de Cloud.'
    }
} else {
    $verdictCode = 'INDETERMINADO'
    $machineClass = 'INCERTO'
    $machineShortType = ('OUTRA (' + $displayVersion + ')')
    $verdictTitle = ('CONFERIR MANUALMENTE (VERSAO ' + $displayVersion + ')')
    $verdictSummary = 'Versao diferente de 25H2 e 26H2. Pressione [L] para ver o log completo.'
}

if ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0) {
    $verdictSummary += ' ALERTA: itens de Cloud e Normal presentes!'
}

Write-ScanStep 'Classificacao forense concluida!' $true
Start-Sleep -Milliseconds 350

# ==============================================================================
# 11. COMPARACAO MAQUINA x USUARIO + RELATORIO COMPLETO (.TXT / LOG)
# ==============================================================================
function Compute-DeliveryCheck {
    param([object]$UserObj)

    $serialState = 'NAO_INFORMADO'  # OK | DIVERGE | NAO_INFORMADO
    if ($null -ne $UserObj -and -not [string]::IsNullOrWhiteSpace($UserObj.SeriePlanilha) -and $serial -ne 'N/D') {
        if ($UserObj.SeriePlanilha.Trim().ToUpperInvariant() -eq $serial.ToUpperInvariant()) {
            $serialState = 'OK'
        } else {
            $serialState = 'DIVERGE'
        }
    }

    $exp = if ($null -ne $UserObj) { $UserObj.ExpectedType } else { 'NAO_INFORMADO' }
    $mixedApps = ($normalHitsTotal -gt 0 -and $cloudHitsTotal -gt 0)

    $status = 'CONSULTA'
    $headline = ''
    $subline1 = ''
    $subline2 = ''
    $borderKey = 'Cyan'
    $bgKey = 'BgCyan'
    $fallback = [ConsoleColor]::Cyan
    $meterText = 'MODO CONSULTA'
    $meterKey = 'Cyan'
    $shouldBeep = $false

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
            $subline2 = $script:G_PLAY + '  Pressione [U] para comparar com o usuario (planilha Ctrl+C ou C/N).'
            if ($verdictCode -eq 'NORMAL') {
                $borderKey = 'Green'; $bgKey = 'BgGreen'; $fallback = [ConsoleColor]::Green
                $meterText = 'NORMAL (26H2)'; $meterKey = 'Green'
            } elseif ($verdictCode -eq 'CLOUD') {
                $borderKey = 'Cyan'; $bgKey = 'BgCyan'; $fallback = [ConsoleColor]::Cyan
                $meterText = 'CLOUD (25H2)'; $meterKey = 'Cyan'
            } elseif ($verdictCode -in @('CLOUD_ATUALIZADA','CLOUD_PELOS_APPS','CLOUD_PROVAVEL','UPGRADE_ANTERIOR')) {
                $borderKey = 'Yellow'; $bgKey = 'BgAmber'; $fallback = [ConsoleColor]::Yellow
                $meterText = 'CLOUD / CONFERIR'; $meterKey = 'Yellow'
            } else {
                $borderKey = 'Yellow'; $bgKey = 'BgAmber'; $fallback = [ConsoleColor]::Yellow
                $meterText = 'INDETERMINADO'; $meterKey = 'Yellow'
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
        if ($exp -eq 'NORMAL') {
            $subline2 = $script:G_PLAY + '  Troque por uma maquina NORMAL (Windows 11 Pro 26H2 nativa)!'
        } else {
            $subline2 = $script:G_PLAY + '  Troque por uma maquina CLOUD (25H2 / Yubico / VirtualBox)!'
        }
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
        $headline = $script:G_OK + '  LIBERADO PARA ENTREGA - DADOS CONFEREM!'
        $subline1 = 'Maquina ' + $machineShortType + '  =  Usuario ' + $exp + ($(if ($serialState -eq 'OK') { '  |  Serial OK' } else { '' }))
        if ($verdictCode -eq 'CLOUD_ATUALIZADA') {
            $subline2 = $script:G_PLAY + '  Nota: era 25H2 e atualizou p/ 26H2 pelo update (imagem Cloud OK).'
        } else {
            $subline2 = $script:G_PLAY + '  Validado automaticamente. Pode entregar ao colaborador!'
        }
        $borderKey = 'Green'; $bgKey = 'BgGreen'; $fallback = [ConsoleColor]::Green
        $meterText = 'COMPATIVEIS (' + $machineClass + ' = ' + $exp + ')'; $meterKey = 'Green'
    }

    return [PSCustomObject]@{
        Status      = $status
        Headline    = $headline
        Subline1    = $subline1
        Subline2    = $subline2
        BorderKey   = $borderKey
        BgKey       = $bgKey
        Fallback    = $fallback
        SerialState = $serialState
        MeterText   = $meterText
        MeterKey    = $meterKey
        ShouldBeep  = $shouldBeep
    }
}

function Build-ReportLines {
    param([object]$UserObj, [object]$CheckObj)
    $script:ReportLines.Clear()
    Add-ReportLine '========================================================================'
    Add-ReportLine '   BATFASTDB4 - RESULTADO COMPLETO DA VERIFICACAO (REFRESH TOTVS)'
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

    if ($null -ne $UserObj -and $UserObj.ExpectedType -ne 'NAO_INFORMADO') {
        Add-ReportSection '0. COMPARACAO COM USUARIO INFORMADO'
        Add-ReportKV 'Origem da informacao' $UserObj.Source
        Add-ReportKV 'Perfil esperado' $UserObj.ExpectedType
        Add-ReportKV 'Nome' $UserObj.Nome
        Add-ReportKV 'E-mail' $UserObj.Email
        Add-ReportKV 'Coluna Padrao' $UserObj.Padrao
        Add-ReportKV 'Modelo / Patrimonio' ($UserObj.Modelo + ' / ' + $UserObj.Patrimonio)
        Add-ReportKV 'Serial na planilha' ($(if ($UserObj.SeriePlanilha) { $UserObj.SeriePlanilha } else { 'N/D' }))
        Add-ReportKV 'Serial BIOS x Planilha' $CheckObj.SerialState
        if ($UserObj.PSObject.Properties['BeyondTrust'] -and -not [string]::IsNullOrWhiteSpace($UserObj.BeyondTrust)) {
            Add-ReportKV 'BeyondTrust (planilha)' $UserObj.BeyondTrust
        }
        if ($UserObj.PSObject.Properties['PacoteOffice'] -and -not [string]::IsNullOrWhiteSpace($UserObj.PacoteOffice)) {
            Add-ReportKV 'Pacote Office (planilha)' $UserObj.PacoteOffice
        }
        if ($UserObj.PSObject.Properties['WebAgent'] -and -not [string]::IsNullOrWhiteSpace($UserObj.WebAgent)) {
            Add-ReportKV 'WebAgent (planilha)' $UserObj.WebAgent
        }
        if ($UserObj.PSObject.Properties['FieldResp'] -and -not [string]::IsNullOrWhiteSpace($UserObj.FieldResp)) {
            Add-ReportKV 'Field responsavel' $UserObj.FieldResp
        }
    }

    if ($null -ne $script:ChecklistResults -and $script:ChecklistResults.Count -gt 0) {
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
    Add-ReportKV 'Source OS era 25H2' ($(if ($sourceWas25H2) { 'SIM - ' + (Format-DateBR $source25H2Entry.InstallDate) } else { 'NAO' }))
    Add-ReportKV 'eKB 26H2 pos-instalacao' ($(if ($ekb26H2PostInstall) { 'SIM - ' + (Format-DateBR $ekb26H2Entry.InstallTime) } elseif ($ekb26H2NearInstall) { 'NAO (pre-integrado na ISO)' } else { 'NAO' }))
    Add-ReportKV 'Windows Update -> 26H2' ($(if ($wu26H2Upgrade) { 'SIM - ' + (Format-DateBR $wu26H2Entry.Date) + ' (' + $wu26H2Entry.ResultLabel + ')' } else { 'NAO' }))
    Add-ReportKV 'Politica fixada em 25H2' ($(if ($policyPinned25H2) { 'SIM - TargetReleaseVersionInfo = 25H2' } else { 'NAO' }))
    Add-ReportKV 'Pasta C:\Windows.old' ($(if ($hasWindowsOld) { 'SIM - Pasta presente' } else { 'NAO' }))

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
    Add-ReportLine '  FIM DO RELATORIO - BATFASTDB4'
    Add-ReportLine '========================================================================'
}

# ==============================================================================
# 12. DASHBOARD VISUAL (ESTILO GEMINI CLI - CABE 100% SEM ROLAR)
# ==============================================================================
function Show-Dashboard {
    param([object]$UserObj, [object]$CheckObj, [string]$StatusMessage = '')
    try { Clear-Host } catch {}

    $hdr = '  ' + $script:G_STAR + ' BATFASTDB4  ' + $script:G_MID + '  Refresh Verifier  ' + $script:G_MID + '  Cloud (25H2) vs Normal (26H2)'
    Write-GradientLine -Text $hdr -FallbackColor Cyan -Bold
    Write-Host ''

    # Card principal de veredito / alerta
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

    # Dois cards lado a lado: Maquina (36) + gap (2) + Usuario (36) = 74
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
        $serLine = ' Serial  : ' + (ConvertTo-Ansi (Cut-Text $serVal $serMax) 'White') + ($(if ($serBadge) { ' ' + $serBadge } else { '' }))
        $uTypeLabel = if ($UserObj.ExpectedType -eq 'NAO_INFORMADO') { 'NAO DEFINIDO' } else { $UserObj.ExpectedType + ' (' + $UserObj.Source + ')' }
        $rightRows = @(
            (' Tipo    : ' + (ConvertTo-Ansi (Cut-Text $uTypeLabel 22) $uColor -Bold)),
            (' Nome    : ' + (ConvertTo-Ansi (Cut-Text $UserObj.Nome 22) 'White')),
            (' Padrao  : ' + (ConvertTo-Ansi (Cut-Text $UserObj.Padrao 22) 'Muted')),
            $serLine
        )
        $rBorder = if ($CheckObj.Status -eq 'DIVERGE') { 'Red' } elseif ($CheckObj.Status -eq 'LIBERADO') { 'Green' } else { 'Border' }
    }

    $topPair = (Get-BoxTop 'Maquina detectada' 36 $mColor $mColor) + '  ' + (Get-BoxTop 'Usuario informado' 36 $rBorder $rBorder)
    Write-VtOrColor $topPair Cyan
    for ($i = 0; $i -lt 4; $i++) {
        $pair = (Get-BoxLine $leftRows[$i] 36 $mColor) + '  ' + (Get-BoxLine $rightRows[$i] 36 $rBorder)
        Write-VtOrColor $pair Gray
    }
    $botPair = (Get-BoxBot 36 $mColor) + '  ' + (Get-BoxBot 36 $rBorder)
    Write-VtOrColor $botPair DarkGray
    Write-Host ''

    # Card de Diagnostico Visual (barras estilo Gemini CLI)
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
    $compatLbl = ConvertTo-Ansi (Cut-Text $CheckObj.MeterText 26) $CheckObj.MeterKey -Bold
    Write-VtOrColor (Get-BoxLine ('  Entrega (Maq x Usr) [' + $compatGlyph + '] ' + $compatLbl) 74) Gray
    Write-VtOrColor (Get-BoxBot 74) DarkGray
    Write-Host ''

    # Card compacto de Evidencias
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
        $short = Cut-Text $r.Label 12
        $sym = if ($r.Found) { ConvertTo-Ansi $script:G_OK 'Cyan' } else { ConvertTo-Ansi $script:G_DOT_E 'Muted' }
        $txt = if ($r.Found) { ConvertTo-Ansi $short 'Text' } else { ConvertTo-Ansi $short 'Muted' }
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
    $meta = '  Host: ' + (Cut-Text $hostname 18) + ' ' + $script:G_MID + ' ' + $installedApps.Count + ' apps ' + $script:G_MID + ' ' + $startupItems.Count + ' startup ' + $script:G_MID + ' ' + ($(if ($isAdmin) { 'Admin' } else { 'Sem Admin' }))
    Write-VtOrColor (Get-BoxLine (ConvertTo-Ansi $meta 'Muted') 74) DarkGray
    Write-VtOrColor (Get-BoxBot 74) DarkGray

    if (-not [string]::IsNullOrWhiteSpace($StatusMessage)) {
        Write-VtOrColor ('  ' + (ConvertTo-Ansi $StatusMessage 'Green')) Green
    } else {
        Write-Host ''
    }

    $footer = '  ' +
        (ConvertTo-Ansi '[L]' 'Cyan' -Bold) + ' Log   ' +
        (ConvertTo-Ansi '[S]' 'Cyan' -Bold) + ' Salvar .txt   ' +
        (ConvertTo-Ansi '[U]' 'Cyan' -Bold) + ' Trocar usr   ' +
        (ConvertTo-Ansi '[Enter/C]' 'Green' -Bold) + ' Checklist Field   ' +
        (ConvertTo-Ansi '[Q]' 'Muted' -Bold) + ' Sair'
    Write-VtOrColor $footer White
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
        $outPath = Join-Path $desktop ('Relatorio_' + $safeHost + '_' + $safeSerial + '_' + $stamp + '.txt')
        [IO.File]::WriteAllLines($outPath, $script:ReportLines.ToArray(), [Text.UTF8Encoding]::new($true))
        return ($script:G_OK + ' Salvo em: ' + (Cut-Text $outPath 56))
    } catch {
        return '! Nao foi possivel salvar o arquivo .txt.'
    }
}

# ==============================================================================
# 13. CONFIRMACAO DE DIVERGENCIA + CHECKLIST HUMANO (FIELD)
# ==============================================================================
$script:DivergenceOverrideNote = ''
$script:ChecklistResults = New-Object 'System.Collections.Generic.List[object]'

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
    if ($reasons.Count -eq 0) {
        $reasons.Add($CheckObj.Subline1) | Out-Null
    }
    return @($reasons)
}

function Show-ReportViewer {
    param([object]$CheckObj)
    try { Clear-Host } catch {}
    foreach ($ln in $script:ReportLines) {
        if ($ln -match '^\|\s*(VEREDITO|ENTREGA|RESUMO)') { Write-Host $ln -ForegroundColor $CheckObj.Fallback }
        elseif ($ln -match '^===') { Write-Host $ln -ForegroundColor DarkGray }
        elseif ($ln -match '^\s+[0-5]B?\.\s+') { Write-Host $ln -ForegroundColor White }
        elseif ($ln -match '^\s+\*\*\*') { Write-Host $ln -ForegroundColor Yellow }
        elseif ($ln -match '^\s+\[OK\]') { Write-Host $ln -ForegroundColor Green }
        elseif ($ln -match '^\s+\[PENDENTE\]') { Write-Host $ln -ForegroundColor DarkYellow }
        elseif ($ln -match '^\s+\[SIM\]') { Write-Host $ln -ForegroundColor Cyan }
        elseif ($ln -match '^\s+\[ATIVO') { Write-Host $ln -ForegroundColor Green }
        elseif ($ln -match '^\s+\[DESATIVADO') { Write-Host $ln -ForegroundColor DarkYellow }
        else { Write-Host $ln -ForegroundColor Gray }
    }
    Write-Host ''
    [void](Read-Host '  Pressione Enter para voltar')
}

function Confirm-DivergenceIfNeeded {
    param([object]$UserObj, [object]$CheckObj)
    $script:DivergenceOverrideNote = ''
    if ($CheckObj.Status -notin @('DIVERGE', 'ATENCAO')) {
        return 'CONTINUE'
    }

    if ($CheckObj.ShouldBeep) {
        try {
            [Console]::Beep(620, 180)
            [Console]::Beep(420, 220)
        } catch {}
    }

    $reasons = @(Get-DivergenceDetails -UserObj $UserObj -CheckObj $CheckObj)
    $boxBorder = if ($CheckObj.Status -eq 'DIVERGE') { 'Red' } else { 'Yellow' }
    $boxBg     = if ($CheckObj.Status -eq 'DIVERGE') { 'BgRed' } else { 'BgAmber' }
    $boxFall   = if ($CheckObj.Status -eq 'DIVERGE') { [ConsoleColor]::Red } else { [ConsoleColor]::Yellow }
    $boxTitle  = if ($CheckObj.Status -eq 'DIVERGE') { 'AVISO DE DIVERGENCIA DETECTADA' } else { 'AVISO - REVISAO NECESSARIA' }

    while ($true) {
        try { Clear-Host } catch {}
        Write-Host ''
        $hdr = '  ' + $script:G_STAR + ' BATFASTDB4  ' + $script:G_MID + '  Alerta antes de prosseguir'
        Write-GradientLine -Text $hdr -FallbackColor Cyan -Bold
        Write-Host ''

        Write-VtOrColor (Get-BoxTop $boxTitle 74 $boxBorder $boxBorder) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi (Cut-Text $CheckObj.Headline 68) $boxBorder -Bold)) 74 $boxBorder $boxBg) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi ('Hostname: ' + $hostname + '  |  BIOS Serial: ' + $serial) 'White')) 74 $boxBorder $boxBg) $boxFall
        Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi ('Maquina : ' + $machineShortType + '  |  Win ' + $displayVersion + ' (' + $fullBuild + ')') 'Text')) 74 $boxBorder $boxBg) $boxFall
        if ($null -ne $UserObj -and $UserObj.Source -ne 'Consulta') {
            $uInfo = 'Usuario : ' + (Cut-Text $UserObj.Nome 26) + '  |  Esperado: ' + $UserObj.ExpectedType
            Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi $uInfo 'Text')) 74 $boxBorder $boxBg) $boxFall
        }
        Write-VtOrColor (Get-BoxBot 74 $boxBorder) $boxFall
        Write-Host ''

        Write-VtOrColor (Get-BoxTop 'Detalhes encontrados' 74 'Border' 'White') Cyan
        foreach ($r in $reasons) {
            $line1 = Cut-Text $r 66
            Write-VtOrColor (Get-BoxLine ('  ' + (ConvertTo-Ansi $script:G_FAIL $boxBorder -Bold) + ' ' + (ConvertTo-Ansi $line1 'White')) 74) Gray
            if ($r.Length -gt 66) {
                $rest = $r.Substring(66).Trim()
                Write-VtOrColor (Get-BoxLine ('    ' + (ConvertTo-Ansi (Cut-Text $rest 66) 'Muted')) 74) Gray
            }
        }
        Write-VtOrColor (Get-BoxBot 74) DarkGray
        Write-Host ''

        $q1 = (Read-Host '  Deseja continuar mesmo assim? [S] Sim  /  [N] Nao  /  [L] Log  /  [U] Trocar usr').Trim()
        if ($q1 -match '^(?i)(l|log|ver)$') {
            Show-ReportViewer -CheckObj $CheckObj
            continue
        }
        if ($q1 -match '^(?i)(u|usr|usuario|trocar)$') {
            return 'CHANGE_USER'
        }
        if ($q1 -match '^(?i)(s|sim|y|yes)$') {
            Write-Host ''
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'CONFIRMACAO OBRIGATORIA:' $boxBorder -Bold) + ' ' + (ConvertTo-Ansi 'Voce assumira o risco de prosseguir com divergencia.' 'Text')) $boxFall
            $q2 = (Read-Host '  Digite CONFIRMAR para continuar mesmo assim (ou Enter para cancelar)').Trim()
            if ($q2.ToUpperInvariant() -eq 'CONFIRMAR') {
                $script:DivergenceOverrideNote = 'DIVERGENCIA/ALERTA CONFIRMADO MANUALMENTE pelo Field em ' + (Format-DateBR (Get-Date))
                Build-ReportLines -UserObj $UserObj -CheckObj $CheckObj
                return 'CONTINUE'
            }
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Confirmacao cancelada. Nada foi alterado.' 'Yellow')) Yellow
            Start-Sleep -Milliseconds 900
            continue
        }

        # Qualquer outra resposta (N / Enter) -> oferece opcoes seguras antes de encerrar
        Write-Host ''
        $qAbort = (Read-Host '  [U] Trocar usuario   [L] Ver log   [S] Salvar .txt   [Enter] Encerrar').Trim()
        if ($qAbort -match '^(?i)(u|usr|usuario|trocar)$') {
            return 'CHANGE_USER'
        } elseif ($qAbort -match '^(?i)(l|log|ver)$') {
            Show-ReportViewer -CheckObj $CheckObj
            continue
        } elseif ($qAbort -match '^(?i)(s|sim|salvar)$') {
            $savedMsg = Save-ReportTxt
            Write-VtOrColor ('  ' + (ConvertTo-Ansi $savedMsg 'Green')) Green
            Start-Sleep -Milliseconds 1400
            return 'ABORT'
        } else {
            return 'ABORT'
        }
    }
}

function Get-FieldChecklistItems {
    param([object]$UserObj)

    $appTip = 'Confira apps padrao (Chrome, Office, BeyondTrust, CrowdStrike)'
    if ($machineClass -eq 'CLOUD') {
        $appTip = 'Cloud: confirme Yubico Auth, YubiKey CLI, VirtualBox e apps padrao'
    }
    $extraReq = @()
    if ($null -ne $UserObj) {
        if ($UserObj.PSObject.Properties['BeyondTrust'] -and -not [string]::IsNullOrWhiteSpace($UserObj.BeyondTrust)) {
            $extraReq += ('BT: ' + $UserObj.BeyondTrust)
        }
        if ($UserObj.PSObject.Properties['PacoteOffice'] -and -not [string]::IsNullOrWhiteSpace($UserObj.PacoteOffice)) {
            $extraReq += ('Office: ' + $UserObj.PacoteOffice)
        }
        if ($UserObj.PSObject.Properties['WebAgent'] -and -not [string]::IsNullOrWhiteSpace($UserObj.WebAgent)) {
            $extraReq += ('WebAgent: ' + $UserObj.WebAgent)
        }
    }
    if ($extraReq.Count -gt 0) {
        $appTip = 'Planilha -> ' + ($extraReq -join ' | ')
    }

    $startupTip = 'Confira programas que iniciam com o Windows'
    if ($machineClass -eq 'CLOUD') {
        $startupTip = 'Cloud: confirme VBoxTray e agentes de seguranca ativos'
    }

    return @(
        [PSCustomObject]@{ Id = 1;  Title = 'Apps Instalados (Configuracoes)';    Tip = $appTip;                                               Target = 'ms-settings:appsfeatures';   Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 2;  Title = 'Programas e Recursos (Painel Win32)'; Tip = 'Visao classica de instalacoes (Office, BeyondTrust, drivers)'; Target = 'appwiz.cpl';                 Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 3;  Title = 'Sistema / Sobre (Windows e Serial)'; Tip = 'Confirme Windows 11 Pro, versao ' + $displayVersion + ' e hostname ' + $hostname; Target = 'ms-settings:about'; Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 4;  Title = 'Windows Update';                      Tip = 'Verifique se nao ha atualizacoes criticas ou reinicio pendente'; Target = 'ms-settings:windowsupdate'; Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 5;  Title = 'Aplicativos de Inicializacao';        Tip = $startupTip;                                           Target = 'ms-settings:startupapps';    Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 6;  Title = 'Impressoras e Scanners';              Tip = 'Confirme CloudPrinter ou impressoras solicitadas';    Target = 'ms-settings:printers';       Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 7;  Title = 'Aplicativos Padrao (Navegador/PDF)';  Tip = 'Confirme Chrome / Adobe como padrao se necessario';   Target = 'ms-settings:defaultapps';    Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 8;  Title = 'Conta Corporativa (AD / Entra ID)';   Tip = 'Confirme vinculo corporativo (' + $joinStatus + ')';  Target = 'ms-settings:workplace';      Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 9;  Title = 'Gerenciador de Dispositivos';         Tip = 'Confira se nao ha driver com alerta amarelo';         Target = 'devmgmt.msc';                Opened = $false; Checked = $false }
        [PSCustomObject]@{ Id = 10; Title = 'Servicos do Windows';                 Tip = 'Verifique CrowdStrike, KACE, BeyondTrust e agentes';  Target = 'services.msc';               Opened = $false; Checked = $false }
    )
}

function Open-FieldChecklistItem {
    param([string]$Target)
    try {
        Start-Process -FilePath $Target -ErrorAction Stop | Out-Null
        return $true
    } catch {
        try {
            if ($Target -like 'ms-settings:*') {
                Start-Process -FilePath 'explorer.exe' -ArgumentList $Target -ErrorAction Stop | Out-Null
                return $true
            } elseif ($Target -like '*.cpl' -or $Target -like '*.msc') {
                Start-Process -FilePath 'mmc.exe' -ArgumentList $Target -ErrorAction Stop | Out-Null
                return $true
            }
        } catch {}
        return $false
    }
}

function Save-ChecklistSnapshot {
    param([object[]]$Items, [object]$UserObj, [object]$CheckObj)
    $script:ChecklistResults.Clear()
    foreach ($it in $Items) {
        $openedText = if ($it.Opened) { 'aberto' } else { 'nao aberto' }
        $script:ChecklistResults.Add([PSCustomObject]@{
            Title      = $it.Title
            Checked    = [bool]$it.Checked
            OpenedText = $openedText
        }) | Out-Null
    }
    Build-ReportLines -UserObj $UserObj -CheckObj $CheckObj
}

function Show-FieldChecklistConsole {
    param([object]$UserObj, [object]$CheckObj)
    $items = @(Get-FieldChecklistItems -UserObj $UserObj)
    try { Clear-Host } catch {}
    Write-Host ''
    Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  -  Checklist Humano (Field)') -FallbackColor Cyan -Bold
    Write-Host ''
    foreach ($it in $items) {
        Write-Host ('  [' + $it.Id + '/' + $items.Count + '] ' + $it.Title) -ForegroundColor Cyan
        Write-Host ('        ' + $it.Tip) -ForegroundColor Gray
        $op = (Read-Host '        Abrir agora? [S=Abrir / Enter=Pular]').Trim()
        if ($op -match '^(?i)(s|sim|y|yes)$') {
            $okOpen = Open-FieldChecklistItem -Target $it.Target
            $it.Opened = $okOpen
        }
        $chk = (Read-Host '        Item verificado e OK? [S/N]').Trim()
        if ($chk -match '^(?i)(s|sim|y|yes)$') { $it.Checked = $true }
        Write-Host ''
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
    } catch {
        return (Show-FieldChecklistConsole -UserObj $UserObj -CheckObj $CheckObj)
    }

    try {
        [System.Windows.Forms.Application]::EnableVisualStyles()

        $bgDark    = [System.Drawing.Color]::FromArgb(15, 23, 42)
        $bgCard    = [System.Drawing.Color]::FromArgb(30, 41, 59)
        $bgCardHi  = [System.Drawing.Color]::FromArgb(22, 54, 78)
        $bgWarn    = [System.Drawing.Color]::FromArgb(69, 26, 3)
        $fgLight   = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $fgMuted   = [System.Drawing.Color]::FromArgb(148, 163, 184)
        $accent    = [System.Drawing.Color]::FromArgb(14, 165, 233)
        $greenOk   = [System.Drawing.Color]::FromArgb(16, 185, 129)
        $amberWarn = [System.Drawing.Color]::FromArgb(245, 158, 11)
        $redAlert  = [System.Drawing.Color]::FromArgb(239, 68, 68)

        $statusColor = switch ($CheckObj.Status) {
            'LIBERADO' { $greenOk }
            'DIVERGE'  { $redAlert }
            'ATENCAO'  { $amberWarn }
            default    { $accent }
        }
        $statusBadge = if ($script:DivergenceOverrideNote) {
            'DIVERGENCIA CONFIRMADA'
        } else {
            $CheckObj.Status
        }

        $form = New-Object System.Windows.Forms.Form
        $form.Text = 'BATFASTDB4 - Checklist Humano (Field)'
        $form.Size = New-Object System.Drawing.Size(560, 680)
        $form.MinimumSize = New-Object System.Drawing.Size(520, 560)
        $form.BackColor = $bgDark
        $form.ForeColor = $fgLight
        $form.TopMost = $true
        $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
        $form.StartPosition = 'Manual'
        $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $posX = [Math]::Max(10, $wa.Right - $form.Width - 16)
        $posY = [Math]::Max(10, $wa.Top + 20)
        $form.Location = New-Object System.Drawing.Point($posX, $posY)

        # Cabecalho
        $hdrPanel = New-Object System.Windows.Forms.Panel
        $hdrPanel.Dock = 'Top'
        $hdrPanel.Height = if ($script:DivergenceOverrideNote) { 104 } else { 78 }
        $hdrPanel.BackColor = $bgCard
        $hdrPanel.Padding = New-Object System.Windows.Forms.Padding(12, 8, 12, 8)
        $form.Controls.Add($hdrPanel)

        $lblTitle = New-Object System.Windows.Forms.Label
        $lblTitle.Text = 'Checklist Humano - Verificacao Field'
        $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
        $lblTitle.ForeColor = $fgLight
        $lblTitle.Location = New-Object System.Drawing.Point(14, 10)
        $lblTitle.AutoSize = $true
        $hdrPanel.Controls.Add($lblTitle)

        $lblBadge = New-Object System.Windows.Forms.Label
        $lblBadge.Text = $statusBadge
        $lblBadge.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
        $lblBadge.ForeColor = $statusColor
        $lblBadge.Location = New-Object System.Drawing.Point(345, 14)
        $lblBadge.Width = 185
        $lblBadge.TextAlign = 'MiddleRight'
        $hdrPanel.Controls.Add($lblBadge)

        $lblMeta = New-Object System.Windows.Forms.Label
        $lblMeta.Text = ('Host: ' + $hostname + '  |  Serial: ' + $serial + '  |  Maq: ' + $machineShortType)
        $lblMeta.ForeColor = $fgMuted
        $lblMeta.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
        $lblMeta.Location = New-Object System.Drawing.Point(15, 36)
        $lblMeta.Width = 515
        $hdrPanel.Controls.Add($lblMeta)

        $uSummary = 'Usuario: ' + (Cut-Text $UserObj.Nome 28) + '  |  Esperado: ' + $UserObj.ExpectedType
        $lblUser = New-Object System.Windows.Forms.Label
        $lblUser.Text = $uSummary
        $lblUser.ForeColor = $fgLight
        $lblUser.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
        $lblUser.Location = New-Object System.Drawing.Point(15, 55)
        $lblUser.Width = 515
        $hdrPanel.Controls.Add($lblUser)

        if ($script:DivergenceOverrideNote) {
            $lblWarn = New-Object System.Windows.Forms.Label
            $lblWarn.Text = 'AVISO: Divergencia confirmada manualmente pelo Field. Confira tudo com atencao!'
            $lblWarn.BackColor = $bgWarn
            $lblWarn.ForeColor = $amberWarn
            $lblWarn.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
            $lblWarn.Location = New-Object System.Drawing.Point(14, 76)
            $lblWarn.Size = New-Object System.Drawing.Size(514, 21)
            $lblWarn.TextAlign = 'MiddleLeft'
            $lblWarn.Padding = New-Object System.Windows.Forms.Padding(6, 0, 0, 0)
            $hdrPanel.Controls.Add($lblWarn)
        }

        # Barra de progresso e botao guiado "Abrir 1 por 1"
        $topCtrl = New-Object System.Windows.Forms.Panel
        $topCtrl.Dock = 'Top'
        $topCtrl.Height = 64
        $topCtrl.BackColor = $bgDark
        $form.Controls.Add($topCtrl)

        $lblProg = New-Object System.Windows.Forms.Label
        $lblProg.Text = 'Verificados: 0 / ' + $items.Count
        $lblProg.ForeColor = $fgLight
        $lblProg.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $lblProg.Location = New-Object System.Drawing.Point(15, 10)
        $lblProg.AutoSize = $true
        $topCtrl.Controls.Add($lblProg)

        $progBar = New-Object System.Windows.Forms.ProgressBar
        $progBar.Location = New-Object System.Drawing.Point(15, 33)
        $progBar.Size = New-Object System.Drawing.Size(315, 18)
        $progBar.Minimum = 0
        $progBar.Maximum = $items.Count
        $progBar.Value = 0
        $topCtrl.Controls.Add($progBar)

        $btnNext = New-Object System.Windows.Forms.Button
        $btnNext.Text = 'Iniciar 1 por 1 (1/' + $items.Count + ')'
        $btnNext.Location = New-Object System.Drawing.Point(344, 18)
        $btnNext.Size = New-Object System.Drawing.Size(184, 34)
        $btnNext.BackColor = $accent
        $btnNext.ForeColor = [System.Drawing.Color]::White
        $btnNext.FlatStyle = 'Flat'
        $btnNext.FlatAppearance.BorderSize = 0
        $btnNext.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $btnNext.Cursor = [System.Windows.Forms.Cursors]::Hand
        $topCtrl.Controls.Add($btnNext)

        # Rodape
        $botPanel = New-Object System.Windows.Forms.Panel
        $botPanel.Dock = 'Bottom'
        $botPanel.Height = 62
        $botPanel.BackColor = $bgCard
        $form.Controls.Add($botPanel)

        $lblSaveMsg = New-Object System.Windows.Forms.Label
        $lblSaveMsg.Text = 'Dica: clique em "Iniciar 1 por 1" para abrir cada tela e marque OK.'
        $lblSaveMsg.ForeColor = $fgMuted
        $lblSaveMsg.Font = New-Object System.Drawing.Font('Segoe UI', 8)
        $lblSaveMsg.Location = New-Object System.Drawing.Point(14, 7)
        $lblSaveMsg.Size = New-Object System.Drawing.Size(514, 16)
        $botPanel.Controls.Add($lblSaveMsg)

        $btnSave = New-Object System.Windows.Forms.Button
        $btnSave.Text = 'Salvar .txt'
        $btnSave.Location = New-Object System.Drawing.Point(14, 26)
        $btnSave.Size = New-Object System.Drawing.Size(130, 28)
        $btnSave.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
        $btnSave.ForeColor = $fgLight
        $btnSave.FlatStyle = 'Flat'
        $btnSave.FlatAppearance.BorderSize = 0
        $btnSave.Cursor = [System.Windows.Forms.Cursors]::Hand
        $botPanel.Controls.Add($btnSave)

        $btnClose = New-Object System.Windows.Forms.Button
        $btnClose.Text = 'Concluir Checklist'
        $btnClose.Location = New-Object System.Drawing.Point(344, 26)
        $btnClose.Size = New-Object System.Drawing.Size(184, 28)
        $btnClose.BackColor = $greenOk
        $btnClose.ForeColor = [System.Drawing.Color]::White
        $btnClose.FlatStyle = 'Flat'
        $btnClose.FlatAppearance.BorderSize = 0
        $btnClose.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $btnClose.Cursor = [System.Windows.Forms.Cursors]::Hand
        $botPanel.Controls.Add($btnClose)

        # Lista rolavel dos itens
        $listPanel = New-Object System.Windows.Forms.Panel
        $listPanel.Dock = 'Fill'
        $listPanel.AutoScroll = $true
        $listPanel.BackColor = $bgDark
        $listPanel.Padding = New-Object System.Windows.Forms.Padding(12, 4, 12, 8)
        $form.Controls.Add($listPanel)
        $listPanel.BringToFront()

        $rowState = New-Object 'System.Collections.Generic.List[object]'
        $script:CurrentStepIdx = 0

        $refreshProgress = {
            $doneCount = 0
            for ($k = 0; $k -lt $items.Count; $k++) {
                if ($items[$k].Checked) { $doneCount++ }
                $st = $rowState[$k]
                if ($items[$k].Checked) {
                    $st.Panel.BackColor = [System.Drawing.Color]::FromArgb(16, 48, 38)
                } elseif ($k -eq $script:CurrentStepIdx -and $items[$k].Opened) {
                    $st.Panel.BackColor = $bgCardHi
                } else {
                    $st.Panel.BackColor = $bgCard
                }
            }
            $progBar.Value = $doneCount
            $lblProg.Text = 'Verificados: ' + $doneCount + ' / ' + $items.Count

            $nextIdx = -1
            for ($k = 0; $k -lt $items.Count; $k++) {
                if (-not $items[$k].Opened) { $nextIdx = $k; break }
            }
            if ($nextIdx -ge 0) {
                if ($nextIdx -eq 0) {
                    $btnNext.Text = 'Iniciar 1 por 1 (1/' + $items.Count + ')'
                } else {
                    $btnNext.Text = 'Abrir proximo (' + ($nextIdx + 1) + '/' + $items.Count + ')'
                }
                $btnNext.BackColor = $accent
            } else {
                $btnNext.Text = 'Todos ja abertos!'
                $btnNext.BackColor = [System.Drawing.Color]::FromArgb(71, 85, 105)
            }
        }

        $yPos = 4
        for ($i = 0; $i -lt $items.Count; $i++) {
            $idx = $i
            $item = $items[$idx]

            $card = New-Object System.Windows.Forms.Panel
            $card.Location = New-Object System.Drawing.Point(12, $yPos)
            $card.Size = New-Object System.Drawing.Size(506, 56)
            $card.BackColor = $bgCard
            $listPanel.Controls.Add($card)

            $chk = New-Object System.Windows.Forms.CheckBox
            $chk.Text = ($item.Id.ToString() + '. ' + $item.Title)
            $chk.Location = New-Object System.Drawing.Point(10, 6)
            $chk.Size = New-Object System.Drawing.Size(400, 22)
            $chk.ForeColor = $fgLight
            $chk.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
            $chk.Tag = $idx
            $chk.Add_CheckedChanged({
                param($sender, $e)
                $ti = [int]$sender.Tag
                $items[$ti].Checked = $sender.Checked
                & $refreshProgress
            })
            $card.Controls.Add($chk)

            $lblTip = New-Object System.Windows.Forms.Label
            $lblTip.Text = Cut-Text $item.Tip 68
            $lblTip.Location = New-Object System.Drawing.Point(28, 30)
            $lblTip.Size = New-Object System.Drawing.Size(385, 19)
            $lblTip.ForeColor = $fgMuted
            $lblTip.Font = New-Object System.Drawing.Font('Segoe UI', 7.8)
            $card.Controls.Add($lblTip)

            $btnOpen = New-Object System.Windows.Forms.Button
            $btnOpen.Text = 'Abrir'
            $btnOpen.Location = New-Object System.Drawing.Point(420, 14)
            $btnOpen.Size = New-Object System.Drawing.Size(74, 28)
            $btnOpen.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
            $btnOpen.ForeColor = $fgLight
            $btnOpen.FlatStyle = 'Flat'
            $btnOpen.FlatAppearance.BorderSize = 0
            $btnOpen.Cursor = [System.Windows.Forms.Cursors]::Hand
            $btnOpen.Tag = $idx
            $btnOpen.Add_Click({
                param($sender, $e)
                $ti = [int]$sender.Tag
                $okOpen = Open-FieldChecklistItem -Target $items[$ti].Target
                $items[$ti].Opened = $true
                $script:CurrentStepIdx = $ti
                if ($okOpen) {
                    $sender.Text = 'Aberto'
                    $sender.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                    $lblSaveMsg.Text = 'Aberto: ' + $items[$ti].Title + '. Verifique e marque a caixa.'
                    $lblSaveMsg.ForeColor = $accent
                } else {
                    $lblSaveMsg.Text = 'Nao foi possivel abrir "' + $items[$ti].Target + '" automaticamente.'
                    $lblSaveMsg.ForeColor = $amberWarn
                }
                & $refreshProgress
            })
            $card.Controls.Add($btnOpen)

            $rowState.Add([PSCustomObject]@{ Panel = $card; Check = $chk; Btn = $btnOpen }) | Out-Null
            $yPos += 62
        }

        $btnNext.Add_Click({
            $nextIdx = -1
            for ($k = 0; $k -lt $items.Count; $k++) {
                if (-not $items[$k].Opened) { $nextIdx = $k; break }
            }
            if ($nextIdx -lt 0) {
                $lblSaveMsg.Text = 'Todos os itens ja foram abertos. Marque os OK e conclua.'
                $lblSaveMsg.ForeColor = $greenOk
                return
            }
            $it = $items[$nextIdx]
            $okOpen = Open-FieldChecklistItem -Target $it.Target
            $it.Opened = $true
            $script:CurrentStepIdx = $nextIdx
            $st = $rowState[$nextIdx]
            $listPanel.ScrollControlIntoView($st.Panel)
            if ($okOpen) {
                $st.Btn.Text = 'Aberto'
                $st.Btn.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
                $lblSaveMsg.Text = ('[' + ($nextIdx + 1) + '/' + $items.Count + '] Aberto: ' + $it.Title)
                $lblSaveMsg.ForeColor = $accent
            } else {
                $lblSaveMsg.Text = 'Nao foi possivel abrir "' + $it.Target + '" automaticamente.'
                $lblSaveMsg.ForeColor = $amberWarn
            }
            & $refreshProgress
        })

        $btnSave.Add_Click({
            Save-ChecklistSnapshot -Items $items -UserObj $UserObj -CheckObj $CheckObj
            $msg = Save-ReportTxt
            $lblSaveMsg.Text = Cut-Text $msg 76
            $lblSaveMsg.ForeColor = $greenOk
        })

        $btnClose.Add_Click({
            $unchecked = @($items | Where-Object { -not $_.Checked }).Count
            if ($unchecked -gt 0) {
                $res = [System.Windows.Forms.MessageBox]::Show(
                    ('Ainda existem ' + $unchecked + ' item(ns) sem marcar no checklist.' + [Environment]::NewLine + 'Deseja concluir mesmo assim?'),
                    'Checklist Humano - Confirmacao',
                    [System.Windows.Forms.MessageBoxButtons]::YesNo,
                    [System.Windows.Forms.MessageBoxIcon]::Warning
                )
                if ($res -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            }
            $form.Close()
        })

        & $refreshProgress
        [void]$form.ShowDialog()
        $form.Dispose()
    } catch {
        return (Show-FieldChecklistConsole -UserObj $UserObj -CheckObj $CheckObj)
    }

    Save-ChecklistSnapshot -Items $items -UserObj $UserObj -CheckObj $CheckObj
    return $items
}

# ==============================================================================
# 14. FLUXO PRINCIPAL (DIVERGENCIA -> DASHBOARD -> CHECKLIST HUMANO FIELD)
# ==============================================================================
$currentUserInfo = Request-UserInfo -AutoAcceptClipboard $true
$currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck

while ($true) {
    $gate = Confirm-DivergenceIfNeeded -UserObj $currentUserInfo -CheckObj $currentCheck
    if ($gate -eq 'ABORT') {
        Write-Host ''
        Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Processo encerrado por divergencia (nao confirmado).' 'Red')) Red
        exit 2
    } elseif ($gate -eq 'CHANGE_USER') {
        $currentUserInfo = Request-UserInfo -AutoAcceptClipboard $false
        $currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
        Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck
        continue
    }
    break
}

$openChecklistAtEnd = $false
$statusMsg = if ($script:DivergenceOverrideNote) { 'Divergencia confirmada manualmente. Confira no Checklist Field!' } else { '' }
while ($true) {
    Show-Dashboard -UserObj $currentUserInfo -CheckObj $currentCheck -StatusMessage $statusMsg
    $statusMsg = ''
    $choice = Read-Host '  Opcao (Enter/C = Checklist Field)'
    if ([string]::IsNullOrWhiteSpace($choice) -or $choice -match '^(?i)(c|check|checklist)$') {
        $openChecklistAtEnd = $true
        break
    } elseif ($choice -match '^(?i)(x|q|n|sair)$') {
        break
    } elseif ($choice -match '^(?i)(l|log|ver)$') {
        Show-ReportViewer -CheckObj $currentCheck
    } elseif ($choice -match '^(?i)(s|sim|y|salvar)$') {
        $statusMsg = Save-ReportTxt
    } elseif ($choice -match '^(?i)(u|usr|usuario|trocar)$') {
        $abortFromSwitch = $false
        while ($true) {
            $currentUserInfo = Request-UserInfo -AutoAcceptClipboard $false
            $currentCheck    = Compute-DeliveryCheck -UserObj $currentUserInfo
            $script:DivergenceOverrideNote = ''
            $script:ChecklistResults.Clear()
            Build-ReportLines -UserObj $currentUserInfo -CheckObj $currentCheck
            $gate2 = Confirm-DivergenceIfNeeded -UserObj $currentUserInfo -CheckObj $currentCheck
            if ($gate2 -eq 'ABORT') {
                $abortFromSwitch = $true
                break
            } elseif ($gate2 -eq 'CHANGE_USER') {
                continue
            }
            break
        }
        if ($abortFromSwitch) {
            Write-Host ''
            Write-VtOrColor ('  ' + (ConvertTo-Ansi 'Processo encerrado por divergencia (nao confirmado).' 'Red')) Red
            exit 2
        } elseif ($script:DivergenceOverrideNote) {
            $statusMsg = 'Divergencia confirmada manualmente. Confira no Checklist Field!'
        }
    } else {
        $statusMsg = 'Opcao invalida. Use L, S, U, C/Enter (Checklist) ou Q (Sair).'
    }
}

if ($openChecklistAtEnd) {
    $doneItems = @(Show-FieldChecklistWindow -UserObj $currentUserInfo -CheckObj $currentCheck)
    $okCount = @($doneItems | Where-Object { $_.Checked }).Count
    try { Clear-Host } catch {}
    Write-Host ''
    Write-GradientLine -Text ('  ' + $script:G_STAR + ' BATFASTDB4  -  Verificacao Finalizada') -FallbackColor Cyan -Bold
    Write-Host ''
    Write-VtOrColor (Get-BoxTop 'Resumo da verificacao humana (Field)' 74 'Border' 'White') Cyan
    Write-VtOrColor (Get-BoxLine ('  Checklist marcado : ' + $okCount + ' / ' + $doneItems.Count + ' itens') 74) Gray
    if ($script:DivergenceOverrideNote) {
        Write-VtOrColor (Get-BoxLine ('  Divergencia       : ' + (ConvertTo-Ansi 'CONFIRMADA MANUALMENTE' 'Yellow' -Bold)) 74) Yellow
    } else {
        Write-VtOrColor (Get-BoxLine ('  Veredito          : ' + $currentCheck.Status) 74) Green
    }
    Write-VtOrColor (Get-BoxLine ('  Host / Serial     : ' + $hostname + '  |  ' + $serial) 74) Gray
    Write-VtOrColor (Get-BoxBot 74) DarkGray
    Write-Host ''
    $saveEnd = (Read-Host '  Deseja salvar o relatorio completo (.txt com checklist) no Desktop? [S/N]').Trim()
    if ($saveEnd -match '^(?i)(s|sim|y|yes)$') {
        $endMsg = Save-ReportTxt
        Write-VtOrColor ('  ' + (ConvertTo-Ansi $endMsg 'Green')) Green
        Start-Sleep -Milliseconds 1200
    }
}

exit 0