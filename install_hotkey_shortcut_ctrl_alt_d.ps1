# install_hotkey_shortcut_ctrl_alt_d.ps1  v2  (SafeShowDesktop installer)
# Creates the shortcut that runs SafeShowDesktop with a hotkey. Interactive:
#   1. checks the default hotkey Ctrl+Alt+D and shows whether it is free
#   2. Enter = keep the default, or type another hotkey (allowed even if the default is free or taken)
#   3. checks the chosen hotkey; if taken: choose another or keep it anyway
#   4. location: Start Menu (default) or Desktop
#   5. replaces an older SafeShowDesktop shortcut, creates the new one, prints where it is and how to remove it
# Checks: (a) other .lnk shortcuts in Start Menu / Desktop with the same hotkey - names the file
#         (b) a running program holding the hotkey globally - test RegisterHotKey + UnregisterHotKey at once
#         Not checkable: shortcuts inside programs, AltGr characters of some keyboard layouts (warning only).
# Usage:  powershell -ExecutionPolicy Bypass -File install_hotkey_shortcut_ctrl_alt_d.ps1
#         ... -Uninstall                     removes every SafeShowDesktop shortcut (to the Recycle Bin)
#         ... -CheckOnly 'Ctrl+Shift+K'      only reports whether a hotkey is free, changes nothing
# Hotkey format: two or more of Ctrl / Alt / Shift + one key A-Z, 0-9 or F1-F12 (shortcut hotkeys cannot use the Win key).
# Log: install_hotkey_shortcut_ctrl_alt_d_log.txt (same folder). Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>
param([switch]$Uninstall, [string]$CheckOnly)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'SafeShowDesktop - install hotkey shortcut' } catch {}
$baseDir = $PSScriptRoot
$logFile = Join-Path $baseDir 'install_hotkey_shortcut_ctrl_alt_d_log.txt'
$vbs     = Join-Path $baseDir 'run_toggle_minimize_hidden.vbs'
$default = 'Ctrl+Alt+D'
$places  = [ordered]@{
    'StartMenu' = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
    'Desktop'   = [Environment]::GetFolderPath('Desktop')
}
$scanDirs = @($places['StartMenu'], (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), $places['Desktop'], (Join-Path $env:PUBLIC 'Desktop'))

function Log([string]$msg) {
    if (-not (Test-Path $logFile)) {
        @('# Produced by: install_hotkey_shortcut_ctrl_alt_d.ps1 (SafeShowDesktop installer)', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>') | Set-Content -Path $logFile -Encoding UTF8
    }
    Add-Content -Path $logFile -Value ('{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) -Encoding UTF8
}
function Say([string]$msg, [string]$color = 'Gray') { Write-Host $msg -ForegroundColor $color; Log $msg }

Add-Type -Namespace SSDInstall -Name Hk -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint mods, uint vk);
[DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr hWnd, int id);
'@
$sh = New-Object -ComObject WScript.Shell

# Parse "Ctrl+Alt+D" -> object with display text, .lnk hotkey text, RegisterHotKey modifiers and virtual key. $null if invalid.
function Parse-Hotkey([string]$text) {
    $parts = @($text.ToUpper().Replace('CONTROL', 'CTRL').Split('+') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($parts.Count -lt 3) { return $null }
    $key = $parts[-1]; $mods = @($parts[0..($parts.Count - 2)] | Sort-Object -Unique)
    foreach ($m in $mods) { if ($m -notin 'CTRL', 'ALT', 'SHIFT') { return $null } }
    if ($mods.Count -lt 2) { return $null }
    if ($key -match '^[A-Z0-9]$') { $vk = [int][char]$key }
    elseif ($key -match '^F([1-9]|1[0-2])$') { $vk = 0x6F + [int]$Matches[1] }
    else { return $null }
    $flag = 0; if ('ALT' -in $mods) { $flag += 1 }; if ('CTRL' -in $mods) { $flag += 2 }; if ('SHIFT' -in $mods) { $flag += 4 }
    $order = @('CTRL', 'ALT', 'SHIFT') | Where-Object { $_ -in $mods }
    $disp = (($order | ForEach-Object { $_.Substring(0, 1) + $_.Substring(1).ToLower() }) + $key) -join '+'
    [pscustomobject]@{ Display = $disp; Lnk = (($order + $key) -join '+'); Mods = $flag; Vk = $vk; Norm = ((@($mods) + $key) -join '+') }
}
function Norm-LnkHotkey([string]$k) { $p = Parse-Hotkey $k; if ($p) { $p.Norm } else { '' } }
function Is-Own($lnk) { $lnk.TargetPath -like '*wscript.exe' -and $lnk.Arguments -like '*run_toggle_minimize_hidden.vbs*' }

# All SafeShowDesktop shortcuts (by target), in all scanned folders.
function Get-OwnShortcuts {
    foreach ($d in $scanDirs) {
        if (-not (Test-Path $d)) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue) {
            try { $l = $sh.CreateShortcut($f.FullName) } catch { continue }
            if (Is-Own $l) { [pscustomobject]@{ Path = $f.FullName; Hotkey = $l.Hotkey } }
        }
    }
}

# Returns @{ Free; Lines } for a parsed hotkey.
function Check-Hotkey($hk) {
    $lines = @(); $taken = $false; $ownUses = $false
    foreach ($d in $scanDirs) {
        if (-not (Test-Path $d)) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue) {
            try { $l = $sh.CreateShortcut($f.FullName) } catch { continue }
            if (-not $l.Hotkey -or (Norm-LnkHotkey $l.Hotkey) -ne $hk.Norm) { continue }
            if (Is-Own $l) { $ownUses = $true; $lines += ('  - used by the current SafeShowDesktop shortcut (will be replaced): ' + $f.FullName) }
            else { $taken = $true; $lines += ('  - TAKEN by another shortcut: ' + $f.FullName) }
        }
    }
    if ([SSDInstall.Hk]::RegisterHotKey([IntPtr]::Zero, 0x5D5D, [uint32]($hk.Mods -bor 0x4000), [uint32]$hk.Vk)) {
        [void][SSDInstall.Hk]::UnregisterHotKey([IntPtr]::Zero, 0x5D5D)
        $lines += '  - not held by any running program'
    } elseif ($ownUses) {
        $lines += '  - held globally - expected: the current SafeShowDesktop shortcut registers it at sign-in'
    } else {
        $taken = $true; $lines += '  - TAKEN by a running program (Windows does not say which one)'
    }
    @{ Free = (-not $taken); Lines = $lines }
}
function Show-Check($hk) {
    $r = Check-Hotkey $hk
    if ($r.Free) { Say ($hk.Display + ' : free') 'Green' } else { Say ($hk.Display + ' : TAKEN') 'Yellow' }
    $r.Lines | ForEach-Object { Say $_ }
    $r
}
function Recycle([string]$p) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p, 'OnlyErrorDialogs', 'SendToRecycleBin')
    Say ('Moved to the Recycle Bin: ' + $p)
}

try {
    Log ('--- run: Uninstall=' + $Uninstall + ' CheckOnly=' + $CheckOnly)

    if ($CheckOnly) {
        $hk = Parse-Hotkey $CheckOnly
        if (-not $hk) { Say ('Invalid hotkey: ' + $CheckOnly) 'Red'; return }
        [void](Show-Check $hk); return
    }

    $own = @(Get-OwnShortcuts)

    if ($Uninstall) {
        if (-not $own.Count) { Say 'No SafeShowDesktop shortcut found. Nothing to remove.'; return }
        foreach ($o in $own) { Recycle $o.Path }
        Say 'Uninstalled. The hotkey stops working after you sign out and sign in again.' 'Green'
        Say ('The program files stay in: ' + $baseDir + '  (delete the folder if you no longer need it)')
        return
    }

    Write-Host ''
    Say 'SafeShowDesktop - setup' 'Cyan'
    Say 'Shows the desktop only on the monitor under the mouse cursor (Win+D does all monitors).'
    if ($own.Count) { Say 'Existing SafeShowDesktop shortcut(s) - will be replaced:'; $own | ForEach-Object { Say ('  ' + $_.Path + '   hotkey ' + $_.Hotkey) } }
    Write-Host ''

    # 1) default check
    $defHk = Parse-Hotkey $default
    Say ('Checking the default hotkey ' + $default + ' ...')
    $defCheck = Show-Check $defHk

    # 2-3) choose, check, retry or keep
    $chosen = $null
    while (-not $chosen) {
        Write-Host ''
        $in = Read-Host ('Hotkey [Enter = ' + $default + ', or type another, e.g. Ctrl+Shift+K]')
        if (-not $in) { $hk = $defHk; $r = $defCheck } else {
            $hk = Parse-Hotkey $in
            if (-not $hk) { Say 'Not a valid hotkey. Use two or more of Ctrl/Alt/Shift + a letter, digit or F1-F12.' 'Red'; continue }
            Say ('Checking ' + $hk.Display + ' ...'); $r = Show-Check $hk
        }
        if ($r.Free) { $chosen = $hk; break }
        $a = Read-Host ($hk.Display + ' is taken: one of the two may not work. [R] choose another (default)  [K] keep it anyway')
        if ($a -match '^[Kk]') { $chosen = $hk; Say ('Keeping ' + $hk.Display + ' although it is taken.') 'Yellow' }
    }

    # 4) location
    Write-Host ''
    $loc = Read-Host 'Where to put the shortcut? [1] Start Menu (default, no desktop icon)  [2] Desktop (also clickable)'
    $place = if ($loc -eq '2') { 'Desktop' } else { 'StartMenu' }

    Write-Host ''
    Say 'Note: the hotkey works in every program. If a program uses the same keys itself, the hotkey wins there.' 'DarkYellow'
    Say 'Note: on keyboard layouts with AltGr (e.g. German, Polish) Ctrl+Alt+<key> can type a character - pick a key that does not.' 'DarkYellow'

    # 5) replace old, create new
    foreach ($o in $own) { Recycle $o.Path }
    $lnkPath = Join-Path $places[$place] ('SafeShowDesktop - ' + $chosen.Display + '.lnk')
    $s = $sh.CreateShortcut($lnkPath)
    $s.TargetPath       = Join-Path $env:WINDIR 'System32\wscript.exe'
    $s.Arguments        = '"' + $vbs + '"'
    $s.WorkingDirectory = $baseDir
    $s.Hotkey           = $chosen.Lnk
    $s.Description      = 'SafeShowDesktop - minimize / restore windows on the monitor under the mouse cursor'
    $s.Save()
    Copy-Item -LiteralPath $lnkPath -Destination $baseDir -Force
    $chk = $sh.CreateShortcut($lnkPath)
    Log ('created ' + $lnkPath + ' | hotkey=' + $chk.Hotkey + ' | target=' + $chk.TargetPath + ' ' + $chk.Arguments)

    Write-Host ''
    Say 'Installed.' 'Green'
    Say ('  Hotkey   : ' + $chosen.Display)
    Say ('  Shortcut : ' + $lnkPath)
    Say  '  Remove   : delete that shortcut file, or run this installer with -Uninstall'
    Say  'IMPORTANT: sign out and sign in again - Windows activates shortcut hotkeys only at sign-in.' 'Cyan'
}
catch { Say ('ERROR: ' + $_.Exception.Message) 'Red' }
