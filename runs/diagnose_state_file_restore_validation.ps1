# diagnose_state_file_restore_validation.ps1  v1
# Read-only: for every state file, evaluates each restore-validation condition of v1.1 per window
# (IsWindow, IsIconic, pid match, process start match, pre-minimize monitor match, boot match). Changes nothing.
# Output: console + diagnose_state_file_restore_validation_log.txt (same folder)
#   Line format: <local time yyyy-MM-dd HH:mm:ss> | <state file> | <hwnd hex> | <condition=True/False ...> | <title>
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Diagnose state file restore validation (read-only)' } catch {}
$log  = Join-Path $PSScriptRoot 'diagnose_state_file_restore_validation_log.txt'
if (-not (Test-Path $log)) { @('# Produced by: diagnose_state_file_restore_validation.ps1 (read-only)', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <state file> | <hwnd hex> | <condition=True/False ...> | <title>') | Set-Content $log -Encoding UTF8 }
function Log([string]$m) { $l = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }
$tool = Split-Path $PSScriptRoot -Parent
Add-Type -Path (Join-Path $tool 'bin\MonDeskNative_v1_1.dll')
$files = @(Get-ChildItem (Join-Path $tool 'state') -Filter *.txt -ErrorAction SilentlyContinue)
if (-not $files.Count) { Log 'no state files'; return }
foreach ($f in $files) {
    $content = @(Get-Content $f.FullName -Encoding UTF8)
    $bootLine = $content | Where-Object { $_.StartsWith('# boot_utc_ticks:') } | Select-Object -First 1
    $diffSec = 'n/a'
    if ($bootLine) { $diffSec = [math]::Round(([long]($bootLine.Split(':')[1].Trim()) - [MonDesk.Win]::BootUtcTicks()) / 1e7, 3) }
    Log ($f.Name + ' | boot_diff_s=' + $diffSec + ' | written ' + $f.LastWriteTime.ToString('HH:mm:ss'))
    foreach ($ln in ($content | Where-Object { $_ -and -not $_.StartsWith('#') })) {
        $p = $ln.Split("`t")
        $h = [IntPtr][long]$p[0]; $wpid = [uint32]$p[1]; $pstart = [long]$p[2]; $nmon = $p[3]
        $isWin = [MonDesk.Win]::IsWindow($h)
        $icon  = $isWin -and [MonDesk.Win]::IsIconic($h)
        $pidOk = $isWin -and ([MonDesk.Win]::PidOf($h) -eq $wpid)
        $psNow = [MonDesk.Win]::ProcStart($wpid)
        $monNow = if ($isWin) { [MonDesk.Win]::NormalMonitorKey($h) } else { '-' }
        Log ($f.Name + ' | 0x' + ('{0:X}' -f $h.ToInt64()) + ' | IsWindow=' + $isWin + ' IsIconic=' + $icon + ' pid=' + $pidOk + ' procStart=' + ($psNow -eq $pstart) + ' (saved ' + $pstart + ' now ' + $psNow + ') monitor=' + ($monNow -eq $nmon) + ' (saved ' + $nmon + ' now ' + $monNow + ') | ' + $p[4])
    }
}
