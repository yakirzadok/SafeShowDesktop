# install_hotkey_shortcut_ctrl_alt_d.ps1  v1
# Creates a Start Menu shortcut with hotkey Ctrl+Alt+D that runs run_toggle_minimize_hidden.vbs.
# Aborts (creates nothing) if another .lnk in Start Menu / Desktop already uses Ctrl+Alt+D.
# Uninstall: delete the .lnk printed below.
# Log: install_hotkey_shortcut_ctrl_alt_d_log.txt (same folder)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Install hotkey Ctrl+Alt+D - monitor show desktop' } catch {}
$baseDir = $PSScriptRoot
$logFile = Join-Path $baseDir 'install_hotkey_shortcut_ctrl_alt_d_log.txt'
$vbs     = Join-Path $baseDir 'run_toggle_minimize_hidden.vbs'
$lnkDir  = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$lnkPath = Join-Path $lnkDir 'SafeShowDesktop - Ctrl+Alt+D.lnk'

function Log([string]$msg) {
    if (-not (Test-Path $logFile)) {
        @(
            '# Produced by: install_hotkey_shortcut_ctrl_alt_d.ps1 (SafeShowDesktop tool)'
            '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>'
        ) | Set-Content -Path $logFile -Encoding UTF8
    }
    $line = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Add-Content -Path $logFile -Value $line -Encoding UTF8
    Write-Output $line
}
function NormKey([string]$k) { (($k.ToUpper() -replace 'CONTROL', 'CTRL').Split('+') | ForEach-Object { $_.Trim() } | Sort-Object) -join '+' }

try {
    $sh     = New-Object -ComObject WScript.Shell
    $target = NormKey 'Ctrl+Alt+D'
    $scan   = @($lnkDir, (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), [Environment]::GetFolderPath('Desktop'), (Join-Path $env:PUBLIC 'Desktop'))
    $conflicts = @()
    foreach ($d in $scan) {
        if (-not (Test-Path $d)) { continue }
        foreach ($f in (Get-ChildItem -LiteralPath $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue)) {
            if ($f.FullName -eq $lnkPath) { continue }
            try { $hk = $sh.CreateShortcut($f.FullName).Hotkey } catch { continue }
            if ($hk -and (NormKey $hk) -eq $target) { $conflicts += $f.FullName }
        }
    }
    if ($conflicts.Count -gt 0) { Log ('ABORT: Ctrl+Alt+D already used by: ' + ($conflicts -join ' ; ')); return }

    $s = $sh.CreateShortcut($lnkPath)
    $s.TargetPath       = Join-Path $env:WINDIR 'System32\wscript.exe'
    $s.Arguments        = '"' + $vbs + '"'
    $s.WorkingDirectory = $baseDir
    $s.Hotkey           = 'CTRL+ALT+D'
    $s.Description      = 'Minimize / restore windows on the monitor under the mouse cursor'
    $s.Save()
    $chk = $sh.CreateShortcut($lnkPath)
    Log ('OK: created ' + $lnkPath + ' | hotkey=' + $chk.Hotkey + ' | target=' + $chk.TargetPath + ' ' + $chk.Arguments)
}
catch { Log ('ERROR: ' + $_.Exception.Message) }
