# measure_end_to_end_launch_time_dryrun.ps1  v1
# Measures wall-clock time of a full launch of the toggle script in -DryRun mode (changes no window):
#   A = powershell.exe direct (hidden)       B = wscript.exe + run_toggle_minimize_hidden.vbs path is not measured (async launcher)
# Each run: Start-Process ... -Wait ; time from launch to process exit, milliseconds.
# Output: console + measure_end_to_end_launch_time_dryrun_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss> | run <n> | <total ms launch-to-exit> | <script-internal ms from toggle log>
param([int]$Runs = 3)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Measure end-to-end launch time (dry run)' } catch {}
$log = Join-Path $PSScriptRoot 'measure_end_to_end_launch_time_dryrun_log.txt'
if (-not (Test-Path $log)) {
    @('# Produced by: measure_end_to_end_launch_time_dryrun.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | run <n> | <total ms launch-to-exit of powershell.exe -File toggle -DryRun> | <script-internal ms from toggle log>') | Set-Content $log -Encoding UTF8
}
$toolDir   = Split-Path $PSScriptRoot -Parent
$toggle    = Join-Path $toolDir 'toggle_minimize_windows_on_monitor_under_cursor.ps1'
$toggleLog = Join-Path $toolDir 'toggle_minimize_windows_on_monitor_under_cursor_log.txt'
for ($i = 1; $i -le $Runs; $i++) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $toggle + '"'), '-DryRun') -WindowStyle Hidden -Wait
    $sw.Stop()
    $internal = ((Get-Content $toggleLog -Tail 1 -Encoding UTF8).Split('|')[4]).Trim()
    $line = '{0} | run {1} | {2} | {3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $i, $sw.ElapsedMilliseconds, $internal
    Add-Content $log $line -Encoding UTF8
    Write-Output $line
}
