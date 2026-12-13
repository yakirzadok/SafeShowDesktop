# test_win_d_interaction_on_rightmost_monitor.ps1  v1
# Test: what does Win+D (Shell.Application.ToggleDesktop) do to windows, as seen by the toggle tool?
# Steps: move cursor to rightmost monitor -> list tool candidates -> ToggleDesktop -> re-check each window
#        (IsWindow, IsIconic, IsWindowVisible, cloaked) and tool candidates -> ToggleDesktop again -> re-check.
# Changes nothing permanently: the second ToggleDesktop undoes the first. No state file is read or written.
# Output: console + test_win_d_interaction_on_rightmost_monitor_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss.fff> | <phase> | <message>
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Test - Win+D interaction on rightmost monitor' } catch {}
$log = Join-Path $PSScriptRoot 'test_win_d_interaction_on_rightmost_monitor_log.txt'
if (-not (Test-Path $log)) { @('# Produced by: test_win_d_interaction_on_rightmost_monitor.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss.fff> | <phase> | <message>') | Set-Content $log -Encoding UTF8 }
function Log([string]$ph, [string]$m) { $l = '{0} | {1} | {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $ph, $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }

$tool = Split-Path $PSScriptRoot -Parent
Add-Type -Path (Join-Path $tool 'bin\MonDeskNative_v1_1.dll')
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace TestWinD -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);'
$r = [System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X } | Select-Object -Last 1
[void][TestWinD.Native]::SetCursorPos([int]($r.Bounds.X + $r.Bounds.Width / 2), [int]($r.Bounds.Y + $r.Bounds.Height / 2))
$mon = [MonDesk.Win]::MonitorUnderCursor()
Log 'setup' ('monitor ' + [MonDesk.Win]::MonitorKey($mon))

function State([IntPtr]$h) {
    '0x{0:X} IsWindow={1} IsIconic={2} Visible={3} Cloaked={4} [{5}] {6}' -f $h.ToInt64(), [MonDesk.Win]::IsWindow($h), [MonDesk.Win]::IsIconic($h), [MonDesk.Win]::IsWindowVisible($h), [MonDesk.Win]::IsCloaked($h), [MonDesk.Win]::ClassOf($h), [MonDesk.Win]::TitleOf($h)
}
$before = @([MonDesk.Win]::WindowsOnMonitor($mon))
Log 'before' ('tool candidates = ' + $before.Count)
foreach ($h in $before) { Log 'before' (State $h) }

$shell = New-Object -ComObject Shell.Application
$shell.ToggleDesktop()
Start-Sleep -Milliseconds 1200
$mid = @([MonDesk.Win]::WindowsOnMonitor($mon))
Log 'after_win_d' ('tool candidates = ' + $mid.Count + ' (what Ctrl+Alt+D would minimize now)')
foreach ($h in $before) { Log 'after_win_d' (State $h) }

$shell.ToggleDesktop()
Start-Sleep -Milliseconds 1200
$after = @([MonDesk.Win]::WindowsOnMonitor($mon))
Log 'after_undo' ('tool candidates = ' + $after.Count)
foreach ($h in $before) { Log 'after_undo' (State $h) }
