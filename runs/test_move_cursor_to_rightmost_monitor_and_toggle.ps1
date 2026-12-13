# test_move_cursor_to_rightmost_monitor_and_toggle.ps1  v1
# Test helper: lists monitors, moves the mouse cursor to the center of the rightmost monitor,
# then runs toggle_minimize_windows_on_monitor_under_cursor.ps1 once (real run, not dry-run).
# Output: console + test_move_cursor_to_rightmost_monitor_and_toggle_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Test - move cursor to rightmost monitor and toggle' } catch {}
$log = Join-Path $PSScriptRoot 'test_move_cursor_to_rightmost_monitor_and_toggle_log.txt'
if (-not (Test-Path $log)) {
    @('# Produced by: test_move_cursor_to_rightmost_monitor_and_toggle.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>; monitor bounds = X,Y,Width,Height in pixels') | Set-Content $log -Encoding UTF8
}
function Log([string]$m) { $l = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace TestCur -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);'

$screens = [System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X }
foreach ($s in $screens) { Log ('monitor ' + $s.DeviceName + ' bounds=' + $s.Bounds.X + ',' + $s.Bounds.Y + ',' + $s.Bounds.Width + ',' + $s.Bounds.Height + ' primary=' + $s.Primary) }
$r  = $screens[-1]
$cx = [int]($r.Bounds.X + $r.Bounds.Width / 2)
$cy = [int]($r.Bounds.Y + $r.Bounds.Height / 2)
[void][TestCur.Native]::SetCursorPos($cx, $cy)
$p = [System.Windows.Forms.Cursor]::Position
Log ('cursor moved to rightmost monitor ' + $r.DeviceName + ' at ' + $p.X + ',' + $p.Y)

$toggle = Join-Path (Split-Path $PSScriptRoot -Parent) 'toggle_minimize_windows_on_monitor_under_cursor.ps1'
& $toggle
Log 'toggle script finished; see toggle_minimize_windows_on_monitor_under_cursor_log.txt'
