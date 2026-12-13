# test_installer_v2_conflict_paths.ps1  v1
# Tests the installer v2 conflict detection and the interactive retry flow.
#  A) a helper process holds Ctrl+Shift+K via RegisterHotKey -> installer -CheckOnly must say TAKEN by a running program
#  B) a temporary test shortcut with hotkey Alt+Shift+F5 in Start Menu\Programs\SafeShowDesktop_test
#     -> installer -CheckOnly must name that file; the test shortcut is then sent to the Recycle Bin
#  C) interactive run with piped answers while Ctrl+Shift+K is held:
#     "Ctrl+Shift+K" (taken) -> "R" (choose another) -> "" (default Ctrl+Alt+D) -> "" (Start Menu)
#     Result: the SafeShowDesktop shortcut is recreated with Ctrl+Alt+D in the Start Menu (same as before the test).
# Output: console + test_installer_v2_conflict_paths_log.txt (same folder). Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Test - SafeShowDesktop installer v2 conflict paths' } catch {}
$log = Join-Path $PSScriptRoot 'test_installer_v2_conflict_paths_log.txt'
if (-not (Test-Path $log)) { @('# Produced by: test_installer_v2_conflict_paths.ps1', '# Line format: <local time yyyy-MM-dd HH:mm:ss> | <message>') | Set-Content $log -Encoding UTF8 }
function Log([string]$m) { $l = '{0} | {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Add-Content $log $l -Encoding UTF8; Write-Output $l }
$inst = Join-Path (Split-Path $PSScriptRoot -Parent) 'install_hotkey_shortcut_ctrl_alt_d.ps1'

# helper that holds Ctrl+Shift+K (MOD_CONTROL 2 + MOD_SHIFT 4, VK 0x4B) for 25 s
$holder = Join-Path $PSScriptRoot 'test_hold_hotkey_ctrl_shift_k_25s.ps1'
@(
    '# test helper: holds Ctrl+Shift+K with RegisterHotKey for 25 seconds, then releases it'
    'try { $Host.UI.RawUI.WindowTitle = ''Test helper - holds Ctrl+Shift+K 25 s'' } catch {}'
    'Add-Type -Namespace TH -Name Hk -MemberDefinition ''[DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint m, uint vk); [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);'''
    '[void][TH.Hk]::RegisterHotKey([IntPtr]::Zero, 77, 6, 0x4B); Start-Sleep -Seconds 25; [void][TH.Hk]::UnregisterHotKey([IntPtr]::Zero, 77)'
) | Set-Content -Path $holder -Encoding ASCII
$p = Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $holder + '"')) -WindowStyle Hidden -PassThru
Log ('helper started pid=' + $p.Id); Start-Sleep -Seconds 2

Log 'A) CheckOnly Ctrl+Shift+K while held:'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst -CheckOnly 'Ctrl+Shift+K' 2>&1 | ForEach-Object { Log ('   ' + $_) }

Log 'B) temporary test shortcut with Alt+Shift+F5:'
$tdir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\SafeShowDesktop_test'
New-Item -ItemType Directory -Path $tdir -Force | Out-Null
$tl = Join-Path $tdir 'test conflict shortcut.lnk'
$sh = New-Object -ComObject WScript.Shell; $s = $sh.CreateShortcut($tl); $s.TargetPath = Join-Path $env:WINDIR 'notepad.exe'; $s.Hotkey = 'ALT+SHIFT+F5'; $s.Save()
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst -CheckOnly 'Alt+Shift+F5' 2>&1 | ForEach-Object { Log ('   ' + $_) }
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($tl, 'OnlyErrorDialogs', 'SendToRecycleBin')
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($tdir, 'OnlyErrorDialogs', 'SendToRecycleBin')
Log ('   test shortcut recycled, exists now = ' + (Test-Path $tl))

Log 'C) interactive: Ctrl+Shift+K (taken) -> R -> default -> Start Menu'
("Ctrl+Shift+K`nR`n`n`n") | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst 2>&1 | ForEach-Object { Log ('   ' + $_) }
Log ('   installer log tail: ' + ((Get-Content (Join-Path (Split-Path $PSScriptRoot -Parent) 'install_hotkey_shortcut_ctrl_alt_d_log.txt') -Tail 1)))
