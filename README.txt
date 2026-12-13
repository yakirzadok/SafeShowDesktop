SafeShowDesktop - "Show desktop" for one monitor (README v3, for tool v1.1)
Design decisions and the full reasoning behind them: DESIGN_DECISIONS.txt
================================================================================

WHY THIS EXISTS
  You present a PowerPoint slideshow in a Zoom (or Teams / Meet) meeting: the slideshow runs full
  screen on one monitor, shared with the participants, and you keep working on the other monitor(s).
  Press Win+D to get to your desktop there - and Windows minimizes the PowerPoint slideshow too.
  The participants suddenly see your desktop instead of your slides.
  Ctrl+Alt+D shows the desktop only on the monitor under the mouse cursor; the PowerPoint slideshow
  on the shared monitor keeps running.
  Note: keep the mouse on the monitor you want cleared - pressing with the cursor on the slideshow
  monitor minimizes the slideshow.

WHAT IT DOES
  Ctrl+Alt+D acts on the monitor under the mouse cursor only:
    1st press : minimizes the normal windows on that monitor and remembers them.
    2nd press : restores the windows it minimized (original Z-order, top window gets focus).
  Each monitor is independent (one state file per monitor).
  Win+D still works as before (all monitors).

FILES
  toggle_minimize_windows_on_monitor_under_cursor.ps1   the tool (PowerShell + compiled C# helper)
  run_toggle_minimize_hidden.vbs                        hidden launcher used by the shortcut (no console flash)
  install_hotkey_shortcut_ctrl_alt_d.ps1                installer v2: choose hotkey + location, conflict checks, -Uninstall
  SafeShowDesktop - Ctrl+Alt+D.lnk copy of the installed shortcut (reference only)
  bin\MonDeskNative_v1_1.dll                            compiled helper, built automatically on first run
  state\minimized_windows_monitor_<L_T_R_B>.txt         windows minimized per monitor (deleted on next press)
  toggle_minimize_windows_on_monitor_under_cursor_log.txt   one line per press (see header in the file)
  versions\<version>_<date>\                            snapshots for rollback
  runs\                                                 test scripts and their logs
  backup_current_version_snapshot.ps1 -Version <v> -Message <text> [-Push]
                                                        saves a version: folder in versions\ AND git commit

INSTALL
  0. Downloaded files: right-click each .ps1 / .vbs > Properties > Unblock (Windows blocks downloaded scripts).
  1. Right-click install_hotkey_shortcut_ctrl_alt_d.ps1 > Run with PowerShell. The installer:
     - checks the default hotkey Ctrl+Alt+D and shows whether it is free;
     - Enter keeps the default, or type another hotkey (two or more of Ctrl/Alt/Shift + A-Z, 0-9 or F1-F12);
     - checks the chosen hotkey; if taken, says by what (shortcut file, or "a running program") and lets you
       choose another or keep it anyway (if two shortcuts share a hotkey, only one of them works);
     - asks where to put the shortcut: Start Menu (default, no desktop icon) or Desktop (also clickable);
     - replaces an older SafeShowDesktop shortcut and prints where the new one is and how to remove it.
     Check a hotkey without installing:  ... install_hotkey_shortcut_ctrl_alt_d.ps1 -CheckOnly 'Ctrl+Shift+K'
     Not detectable: shortcuts inside programs (the global hotkey wins there) and AltGr characters on some
     keyboard layouts (Ctrl+Alt+key can type a character there).
  2. SIGN OUT AND SIGN IN AGAIN. Explorer registers shortcut hotkeys only at sign-in;
     restarting Explorer or copying the shortcut to the Desktop was tested and did NOT help.
  Shortcut location (the installer prints the exact path; name ends with the chosen hotkey):
     Start Menu: %APPDATA%\Microsoft\Windows\Start Menu\Programs\SafeShowDesktop - <hotkey>.lnk
     Desktop:    <your Desktop>\SafeShowDesktop - <hotkey>.lnk

UNINSTALL
  Run the installer with -Uninstall (moves every SafeShowDesktop shortcut to the Recycle Bin), or delete the
  shortcut file it printed. The hotkey stops after the next sign-in. The folder can then be deleted.

BEHAVIOR NOTES
  - Response time about 1 s per press (mostly PowerShell startup; script itself ~0.2 s).
  - Windows running as Administrator are NOT minimized. Accepted limitation - see
    "ADMINISTRATOR WINDOWS - DECISION" below.
  - Restore validates each window: same boot, same process id and start time, same monitor.
    A window that was closed, restored by hand or moved to another monitor is skipped.
  - If nothing from the saved list is still minimized, the press minimizes instead.
    So after a reboot or a forgotten state, at most one extra press fixes it.
  - Double-clicking the shortcut works too; it acts on the monitor where the mouse is (where you clicked).
  - Test without changing anything:  powershell -File toggle_minimize_windows_on_monitor_under_cursor.ps1 -DryRun

ROLLBACK
  Copy the files from versions\<version>_<date>\ over the files in this folder.
  The helper DLL for that version is rebuilt automatically on the next press.
  With git:  git log --oneline   then   git checkout <commit> -- toggle_minimize_windows_on_monitor_under_cursor.ps1

KNOWN OPEN ITEMS
  - Z-order after restore: UWP windows (e.g. Settings) may come up one place higher than before.
  - Old bin\MonDeskNative_v1.dll is unused (left in place).
  - VBScript (used by the launcher) is being phased out by Microsoft in future Windows versions.

WIN+D INTERACTION (tested 2026-12-13, runs\test_win_d_interaction_on_rightmost_monitor_log.txt)
  - Win+D really minimizes the windows (IsIconic=True), on all monitors, including Administrator windows.
  - Ctrl+Alt+D after Win+D on a monitor with no state file: nothing happens (logs NOTHING).
  - Ctrl+Alt+D after Win+D on a monitor that has a state file: restores the listed windows that Win+D
    minimized (except Administrator windows), because they are minimized and pass validation.

ADMINISTRATOR WINDOWS - DECISION (2026-12-13)
  Observed: Administrator PowerShell / Command Prompt windows stay open; the log still says MINIMIZE
  (the script does not verify that each minimize succeeded).
  Cause: UIPI (User Interface Privilege Isolation). A normal (medium integrity) process cannot send
  window commands to a window of an elevated (high integrity) process. Explorer can (Win+D minimizes them).
  The language does not matter: a C# or C exe run normally is blocked the same way.
  Options that would work:
    a) Run the tool elevated via a scheduled task with highest privileges (one UAC at setup, no prompt per
       press). Security: an elevated tool must NOT run from this folder - it is writable by any normal
       program and synced from Google Drive, so anyone who can change the .ps1 or bin\*.dll gets admin
       rights on the next Ctrl+Alt+D (privilege escalation). It would have to run from an admin-only
       folder (e.g. a folder under C:\ProgramData), with a UAC copy on every update. Extra delay
       estimated 100-500 ms (not measured).
    b) "Run as administrator" on the shortcut: UAC prompt on every press - unusable.
    c) An exe with uiAccess=true: must be signed by a trusted certificate (a self-signed one means
       installing a trusted root certificate - a serious security change) and live in Program Files.
       Most invasive.
  Decision: keep the tool non-elevated. Minimizing Administrator windows is rarely needed, and every
  option adds a security exposure or a system change that is not worth it.
