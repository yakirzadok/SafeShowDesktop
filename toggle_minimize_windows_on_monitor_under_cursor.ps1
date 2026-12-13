# toggle_minimize_windows_on_monitor_under_cursor.ps1  v1.1
# Purpose : "Show desktop" for ONE monitor - the monitor under the mouse cursor.
#           Run 1: minimizes all normal windows on that monitor and saves them to a state file.
#           Run 2: restores the saved windows that pass validation, in their original Z-order.
# v1.1    : state file ignored if written before the last boot; a window is restored only if
#           same hwnd + same process id + same process start time + same pre-minimize monitor;
#           restore keeps original Z-order (SW_SHOWNOACTIVATE, wait, SetWindowPos chain).
# Launch  : hotkey Ctrl+Alt+D -> Start Menu shortcut -> run_toggle_minimize_hidden.vbs -> this script (hidden)
# Files   : log   = toggle_minimize_windows_on_monitor_under_cursor_log.txt (same folder)
#           state = state\minimized_windows_monitor_<L_T_R_B>.txt
#           cache = bin\MonDeskNative_v1_1.dll (compiled Win32 helper, rebuilt if missing)
# Params  : -DryRun  list the windows that would be minimized, change nothing
# Rollback: versions\<version>_<date>\ holds earlier copies of this file
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Toggle minimize windows on monitor under cursor' } catch {}
$sw       = [Diagnostics.Stopwatch]::StartNew()
$baseDir  = $PSScriptRoot
$logFile  = Join-Path $baseDir 'toggle_minimize_windows_on_monitor_under_cursor_log.txt'
$stateDir = Join-Path $baseDir 'state'
$binDir   = Join-Path $baseDir 'bin'
$dllFile  = Join-Path $binDir 'MonDeskNative_v1_1.dll'
$key      = '?'
$v11Note  = '# v1.1: ACTION STALE = state file from a previous boot ignored; RESTORE details start with "restored=<n> skipped=<n> wait_ms=<ms until windows left minimized state>"'

function Write-Log([string]$action, [string]$monitor, [int]$count, [string]$details) {
    if (-not (Test-Path $logFile)) {
        @(
            '# Produced by: toggle_minimize_windows_on_monitor_under_cursor.ps1 (SafeShowDesktop tool)'
            '# Line format: <local time yyyy-MM-dd HH:mm:ss.fff> | <ACTION> | <monitor key L_T_R_B, pixels> | <window count> | <elapsed ms since script start> | <details>'
            '# ACTION: MINIMIZE = windows minimized; RESTORE = saved windows restored; NOTHING = no window to act on; DRYRUN = listing only; ERROR = exception text in details'
            '# Window detail format: 0x<hwnd hex> [<window class>] <title> ; windows separated by " ; "'
            $v11Note
        ) | Set-Content -Path $logFile -Encoding UTF8
    }
    elseif (-not (Select-String -Path $logFile -SimpleMatch '# v1.1:' -Quiet)) {
        Add-Content -Path $logFile -Value $v11Note -Encoding UTF8
    }
    $line = '{0} | {1} | {2} | {3} | {4} | {5}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $action, $monitor, $count, $sw.ElapsedMilliseconds, $details
    Add-Content -Path $logFile -Value $line -Encoding UTF8
}

$src = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
namespace MonDesk {
public static class Win {
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }
    [StructLayout(LayoutKind.Sequential)] public struct WINDOWPLACEMENT { public int length; public int flags; public int showCmd; public POINT ptMinPosition; public POINT ptMaxPosition; public RECT rcNormalPosition; }
    [StructLayout(LayoutKind.Sequential)] public struct FILETIME { public uint Low; public uint High; }
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(POINT p, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromRect(ref RECT r, uint flags);
    [DllImport("user32.dll")] public static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT wp);
    [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int idx);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextLength(IntPtr h);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int val, int size);
    [DllImport("kernel32.dll")] public static extern ulong GetTickCount64();
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll")] public static extern bool GetProcessTimes(IntPtr p, out FILETIME c, out FILETIME e, out FILETIME k, out FILETIME u);
    [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);

    static readonly string[] ShellClasses = { "Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd" };

    public static IntPtr MonitorUnderCursor() { POINT p; GetCursorPos(out p); return MonitorFromPoint(p, 2); }
    public static string MonitorKey(IntPtr m) {
        MONITORINFO mi = new MONITORINFO(); mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
        GetMonitorInfo(m, ref mi);
        return mi.rcMonitor.Left + "_" + mi.rcMonitor.Top + "_" + mi.rcMonitor.Right + "_" + mi.rcMonitor.Bottom;
    }
    public static string ClassOf(IntPtr h) { StringBuilder sb = new StringBuilder(256); GetClassName(h, sb, 256); return sb.ToString(); }
    public static string TitleOf(IntPtr h) { int n = GetWindowTextLength(h); StringBuilder sb = new StringBuilder(n + 1); GetWindowText(h, sb, n + 1); return sb.ToString(); }
    public static bool IsCloaked(IntPtr h) { int v = 0; try { if (DwmGetWindowAttribute(h, 14, out v, 4) != 0) return false; } catch { return false; } return v != 0; }

    // Boot time as UTC ticks (100 ns). Jitter of a few ms between calls; compare with a tolerance.
    public static long BootUtcTicks() { return DateTime.UtcNow.Ticks - (long)GetTickCount64() * 10000L; }
    public static uint PidOf(IntPtr h) { uint pid; GetWindowThreadProcessId(h, out pid); return pid; }
    // Process creation time as FILETIME (100 ns since 1601). 0 if the process cannot be opened.
    public static long ProcStart(uint pid) {
        IntPtr p = OpenProcess(0x1000, false, pid);
        if (p == IntPtr.Zero) return 0;
        try { FILETIME c, e, k, u; if (!GetProcessTimes(p, out c, out e, out k, out u)) return 0; return ((long)c.High << 32) | c.Low; }
        finally { CloseHandle(p); }
    }
    // Monitor of the window's restored (normal) rectangle - valid also while the window is minimized.
    public static string NormalMonitorKey(IntPtr h) {
        WINDOWPLACEMENT wp = new WINDOWPLACEMENT(); wp.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
        if (!GetWindowPlacement(h, ref wp)) return "?";
        return MonitorKey(MonitorFromRect(ref wp.rcNormalPosition, 2));
    }

    // Normal app windows on monitor 'mon': visible, not minimized, no owner, not tool window,
    // not cloaked (other virtual desktop / suspended UWP), has a title, not desktop/taskbar.
    // Returned in Z-order, topmost first.
    public static List<IntPtr> WindowsOnMonitor(IntPtr mon) {
        List<IntPtr> list = new List<IntPtr>();
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            if (!IsWindowVisible(h) || IsIconic(h)) return true;
            if (GetWindow(h, 4) != IntPtr.Zero) return true;
            if ((GetWindowLong(h, -20) & 0x80) != 0) return true;
            if (IsCloaked(h)) return true;
            if (GetWindowTextLength(h) == 0) return true;
            if (Array.IndexOf(ShellClasses, ClassOf(h)) >= 0) return true;
            if (MonitorFromWindow(h, 2) != mon) return true;
            list.Add(h); return true;
        }, IntPtr.Zero);
        return list;
    }

    // Restore windows (array is topmost first) without activation, wait until they left the
    // minimized state (max timeoutMs), re-stack them in the original order, activate the top one.
    // Returns the wait time in ms.
    public static int RestoreInOrder(IntPtr[] w, int timeoutMs) {
        for (int i = w.Length - 1; i >= 0; i--) ShowWindowAsync(w[i], 4);
        int waited = 0;
        while (waited < timeoutMs) {
            bool any = false;
            foreach (IntPtr h in w) if (IsIconic(h)) { any = true; break; }
            if (!any) break;
            Thread.Sleep(10); waited += 10;
        }
        const uint flags = 0x0001 | 0x0002 | 0x0010 | 0x4000; // NOSIZE NOMOVE NOACTIVATE ASYNCWINDOWPOS
        for (int i = 0; i < w.Length; i++) SetWindowPos(w[i], i == 0 ? IntPtr.Zero : w[i - 1], 0, 0, 0, 0, flags);
        SetForegroundWindow(w[0]);
        return waited;
    }
}
}
'@

function Describe([IntPtr]$h) { '0x{0:X} [{1}] {2}' -f $h.ToInt64(), [MonDesk.Win]::ClassOf($h), [MonDesk.Win]::TitleOf($h) }

try {
    if (-not ('MonDesk.Win' -as [type])) {
        if (-not (Test-Path $dllFile)) {
            New-Item -ItemType Directory -Path $binDir -Force | Out-Null
            Add-Type -TypeDefinition $src -OutputAssembly $dllFile -OutputType Library
        }
        if (-not ('MonDesk.Win' -as [type])) { Add-Type -Path $dllFile }
    }
    $mon       = [MonDesk.Win]::MonitorUnderCursor()
    $key       = [MonDesk.Win]::MonitorKey($mon)
    $stateFile = Join-Path $stateDir ('minimized_windows_monitor_' + $key + '.txt')

    # Run 2: restore what we minimized earlier on this monitor
    if (-not $DryRun -and (Test-Path $stateFile)) {
        $content = @(Get-Content $stateFile -Encoding UTF8)
        Remove-Item -LiteralPath $stateFile -Force
        $bootLine = $content | Where-Object { $_.StartsWith('# boot_utc_ticks:') } | Select-Object -First 1
        $stale = $true
        if ($bootLine) {
            $savedBoot = [long]($bootLine.Split(':')[1].Trim())
            if ([math]::Abs($savedBoot - [MonDesk.Win]::BootUtcTicks()) -lt 100000000) { $stale = $false }   # tolerance 10 s
        }
        if ($stale) {
            Write-Log 'STALE' $key 0 'state file written before the last boot (or by v1) - ignored, minimizing instead'
        }
        else {
            $toRestore = New-Object System.Collections.Generic.List[IntPtr]
            $skipped = 0
            foreach ($ln in ($content | Where-Object { $_ -and -not $_.StartsWith('#') })) {
                $p = $ln.Split("`t")
                $h = [IntPtr][long]$p[0]; $wpid = [uint32]$p[1]; $pstart = [long]$p[2]; $nmon = $p[3]
                $ok = [MonDesk.Win]::IsWindow($h) -and [MonDesk.Win]::IsIconic($h) -and
                      ([MonDesk.Win]::PidOf($h) -eq $wpid) -and ([MonDesk.Win]::ProcStart($wpid) -eq $pstart) -and
                      ([MonDesk.Win]::NormalMonitorKey($h) -eq $nmon)
                if ($ok) { $toRestore.Add($h) } else { $skipped++ }
            }
            if ($toRestore.Count -gt 0) {
                $waited = [MonDesk.Win]::RestoreInOrder($toRestore.ToArray(), 300)
                $d = 'restored=' + $toRestore.Count + ' skipped=' + $skipped + ' wait_ms=' + $waited + ' | ' + ((@($toRestore | ForEach-Object { Describe $_ })) -join ' ; ')
                Write-Log 'RESTORE' $key $toRestore.Count $d
                return
            }
        }
    }

    # Run 1: minimize windows on this monitor
    $wins    = @([MonDesk.Win]::WindowsOnMonitor($mon))
    $details = (@($wins | ForEach-Object { Describe $_ })) -join ' ; '
    if ($DryRun) {
        Write-Log 'DRYRUN' $key $wins.Count $details
        Write-Output ('Monitor under cursor: ' + $key + '  windows: ' + $wins.Count)
        $wins | ForEach-Object { Write-Output (Describe $_) }
        return
    }
    if ($wins.Count -eq 0) { Write-Log 'NOTHING' $key 0 ''; return }

    New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    $lines = @(
        '# Produced by: toggle_minimize_windows_on_monitor_under_cursor.ps1 v1.1 - windows it minimized on one monitor'
        '# Line format: <hwnd decimal><TAB><process id><TAB><process start FILETIME, 100ns since 1601, 0 = unreadable><TAB><pre-minimize monitor key L_T_R_B><TAB>0x<hwnd hex> [<class>] <title>'
        '# Order: top of Z-order first. File is deleted on the next run on this monitor.'
        ('# boot_utc_ticks: ' + [MonDesk.Win]::BootUtcTicks())
    ) + @($wins | ForEach-Object {
        $wp = [MonDesk.Win]::PidOf($_)
        "{0}`t{1}`t{2}`t{3}`t{4}" -f $_.ToInt64(), $wp, [MonDesk.Win]::ProcStart($wp), [MonDesk.Win]::NormalMonitorKey($_), (Describe $_)
    })
    $lines | Set-Content -Path $stateFile -Encoding UTF8

    foreach ($h in $wins) { [void][MonDesk.Win]::ShowWindowAsync($h, 6) }
    Write-Log 'MINIMIZE' $key $wins.Count $details
}
catch {
    Write-Log 'ERROR' $key 0 ($_.Exception.Message)
    Write-Output ('ERROR: ' + $_.Exception.Message)
}
