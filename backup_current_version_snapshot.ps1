# backup_current_version_snapshot.ps1  v2
# Saves the current state of the tool as a version, in BOTH places:
#   1) versions\<Version>_<yyyy-MM-dd_HHmm>\  - plain folder copy (readable without git)
#   2) git commit "<Version>: <Message>"       - plus push to GitHub with -Push
# Files copied = the files git tracks or would track (respects .gitignore: no logs, state, bin, versions, .lnk).
# Use after each change: every version is saved when it is made, so the previous one always exists.
# Rollback: copy a snapshot folder back, or  git checkout <commit> -- <file>
# Log: backup_current_version_snapshot_log.txt (same folder). Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$Message = 'snapshot',
    [switch]$Push
)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Backup SafeShowDesktop version (folder + git)' } catch {}
$base = $PSScriptRoot
$log  = Join-Path $base 'backup_current_version_snapshot_log.txt'
if (-not (Test-Path $log)) { @('# Produced by: backup_current_version_snapshot.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>') | Set-Content $log -Encoding UTF8 }
function Log([string]$m) { $l = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }
function G { $ErrorActionPreference = 'Continue'; $out = & git -C $base @args 2>&1 | Out-String; Log ('git ' + ($args -join ' ') + ' => ' + $out.Trim()); if ($LASTEXITCODE -ne 0) { throw ('git failed: ' + ($args -join ' ')) } }

# 1) folder snapshot
$dest  = Join-Path $base ('versions\' + $Version + '_' + (Get-Date -Format 'yyyy-MM-dd_HHmm'))
$files = @(& git -C $base ls-files --cached --others --exclude-standard)
if (-not $files.Count) { Log 'ABORT: git returned no files'; return }
foreach ($rel in $files) {
    $src = Join-Path $base $rel
    if (-not (Test-Path -LiteralPath $src)) { continue }
    $to = Join-Path $dest $rel
    New-Item -ItemType Directory -Path (Split-Path $to -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $src -Destination $to
}
Log ('snapshot ' + $Version + ' -> ' + $dest + ' : ' + $files.Count + ' files')

# 2) git commit (+ push)
$trailer = "`n`nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
G add -A
$pending = (& git -C $base status --porcelain | Out-String).Trim()
if ($pending) { G commit -m ($Version + ': ' + $Message + $trailer) } else { Log 'git: nothing to commit (folder snapshot still made)' }
if ($Push) { G -c credential.interactive=false push }
G log --oneline -1
