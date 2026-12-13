# test_toggle_sequence_on_monitors_by_position.ps1  v1
# Test helper: for each step in -Sequence, moves the mouse cursor to the center of that monitor
# and runs toggle_minimize_windows_on_monitor_under_cursor.ps1 once.
# -Sequence : comma list of left | middle | right   (left = smallest X, right = largest X)
# -DelayMs  : pause between steps, milliseconds
# Output: console + test_toggle_sequence_on_monitors_by_position_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss.fff> | <message>; monitor bounds = X,Y,Width,Height in pixels
param([string]$Sequence = 'left,right,left,right', [int]$DelayMs = 1500)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Test - toggle sequence on monitors by position' } catch {}
$log = Join-Path $PSScriptRoot 'test_toggle_sequence_on_monitors_by_position_log.txt'
if (-not (Test-Path $log)) {
    @('# Produced by: test_toggle_sequence_on_monitors_by_position.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss.fff> | <message>; monitor bounds = X,Y,Width,Height in pixels') | Set-Content $log -Encoding UTF8
}
function Log([string]$m) { $l = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace TestSeq -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);'
$screens = @([System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X })
$map = @{ 'left' = $screens[0]; 'right' = $screens[-1]; 'middle' = $screens[[int][math]::Floor($screens.Count / 2)] }
$toggle = Join-Path (Split-Path $PSScriptRoot -Parent) 'toggle_minimize_windows_on_monitor_under_cursor.ps1'

$step = 0
foreach ($pos in ($Sequence.Split(',') | ForEach-Object { $_.Trim().ToLower() })) {
    $step++
    $s = $map[$pos]
    if (-not $s) { Log ('step ' + $step + ': unknown position ' + $pos); continue }
    [void][TestSeq.Native]::SetCursorPos([int]($s.Bounds.X + $s.Bounds.Width / 2), [int]($s.Bounds.Y + $s.Bounds.Height / 2))
    $p = [System.Windows.Forms.Cursor]::Position
    Log ('step ' + $step + ': ' + $pos + ' = ' + $s.DeviceName + ' bounds=' + $s.Bounds.X + ',' + $s.Bounds.Y + ',' + $s.Bounds.Width + ',' + $s.Bounds.Height + ' cursor=' + $p.X + ',' + $p.Y)
    & $toggle
    Start-Sleep -Milliseconds $DelayMs
}
Log 'sequence finished; see toggle_minimize_windows_on_monitor_under_cursor_log.txt'
