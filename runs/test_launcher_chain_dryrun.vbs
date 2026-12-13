' test_launcher_chain_dryrun.vbs  v1
' Test of the launcher chain without the hotkey: wscript -> powershell hidden -> toggle script with -DryRun.
' Same command line as run_toggle_minimize_hidden.vbs plus -DryRun; changes no window. Result: a DRYRUN line in the toggle log.
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(fso.GetParentFolderName(WScript.ScriptFullName))
sh.Run "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\toggle_minimize_windows_on_monitor_under_cursor.ps1"" -DryRun", 0, False
