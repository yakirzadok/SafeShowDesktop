' run_toggle_minimize_hidden.vbs  v1
' Launcher used by the Ctrl+Alt+D Start Menu shortcut.
' Runs toggle_minimize_windows_on_monitor_under_cursor.ps1 with no visible console window (window style 0).
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\toggle_minimize_windows_on_monitor_under_cursor.ps1""", 0, False
