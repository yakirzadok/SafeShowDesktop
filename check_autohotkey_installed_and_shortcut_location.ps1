# check_autohotkey_installed_and_shortcut_location.ps1  v1
# Read-only check: (1) is AutoHotkey installed (uninstall registry, Program Files, PATH, .ahk association)
#                  (2) where the Ctrl+Alt+D shortcut exists (Start Menu / Desktop)
# Output: console + check_autohotkey_installed_and_shortcut_location_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss> | <CHECK> | <result>
$ErrorActionPreference = 'Continue'
try { $Host.UI.RawUI.WindowTitle = 'Check AutoHotkey installed and shortcut location' } catch {}
$log = Join-Path $PSScriptRoot 'check_autohotkey_installed_and_shortcut_location_log.txt'
if (-not (Test-Path $log)) {
    @('# Produced by: check_autohotkey_installed_and_shortcut_location.ps1 (read-only)', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <CHECK> | <result>') | Set-Content $log -Encoding UTF8
}
function Log([string]$c, [string]$m) { $l = '{0} | {1} | {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $c, $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }

$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
$reg = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like '*AutoHotkey*' })
if ($reg.Count) { foreach ($e in $reg) { Log 'REGISTRY' ($e.DisplayName + ' ' + $e.DisplayVersion + ' @ ' + $e.InstallLocation) } } else { Log 'REGISTRY' 'not found' }

$dirs = @((Join-Path $env:ProgramFiles 'AutoHotkey'), (Join-Path ${env:ProgramFiles(x86)} 'AutoHotkey'), (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey'))
$exes = @(foreach ($d in $dirs) { if (Test-Path $d) { Get-ChildItem $d -Recurse -Filter 'AutoHotkey*.exe' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName } })
if ($exes.Count) { Log 'FILES' ($exes -join ' ; ') } else { Log 'FILES' 'no AutoHotkey*.exe in Program Files / LocalAppData\Programs' }

$cmd = @(Get-Command AutoHotkey*.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
if ($cmd.Count) { Log 'PATH' ($cmd -join ' ; ') } else { Log 'PATH' 'not on PATH' }

$assoc = (cmd /c assoc .ahk 2>&1) -join ' '
Log 'ASSOC' $assoc

$name = 'SafeShowDesktop - Ctrl+Alt+D.lnk'
$locs = @{
    'StartMenu_user' = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
    'Desktop_user'   = [Environment]::GetFolderPath('Desktop')
    'Desktop_public' = Join-Path $env:PUBLIC 'Desktop'
}
foreach ($k in $locs.Keys) { Log 'SHORTCUT' ($k + ' = ' + (Test-Path (Join-Path $locs[$k] $name)) + ' (' + $locs[$k] + ')') }
