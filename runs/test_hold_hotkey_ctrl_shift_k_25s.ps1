# test helper: holds Ctrl+Shift+K with RegisterHotKey for 25 seconds, then releases it
try { $Host.UI.RawUI.WindowTitle = 'Test helper - holds Ctrl+Shift+K 25 s' } catch {}
Add-Type -Namespace TH -Name Hk -MemberDefinition '[DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint m, uint vk); [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);'
[void][TH.Hk]::RegisterHotKey([IntPtr]::Zero, 77, 6, 0x4B); Start-Sleep -Seconds 25; [void][TH.Hk]::UnregisterHotKey([IntPtr]::Zero, 77)
