# CyberPath study lock helper for Windows.
# Every 0.8 s it prints the front window's app name and, for browsers, the address bar text as one JSON line.
# It obeys two commands from CyberPath on stdin: "MIN <hwnd>" minimizes a window, "CLOSETAB <hwnd>" presses Ctrl+W in it.
# CyberPath decides what to block (src/logic.js); this script only looks and acts.
$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class CpWin {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
}
"@
$browsers = 'chrome', 'msedge', 'brave', 'firefox', 'opera', 'vivaldi'
$AE = [System.Windows.Automation.AutomationElement]
$editCond = New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)
$stdin = [Console]::In
$pending = $stdin.ReadLineAsync()
while ($true) {
  while ($pending.IsCompleted) {
    $line = $pending.Result
    if ($null -eq $line) { exit 0 } # CyberPath closed the pipe
    $parts = $line.Split(' ')
    $target = [IntPtr][long]$parts[1]
    if ($parts[0] -eq 'MIN') { [CpWin]::ShowWindow($target, 6) | Out-Null }
    elseif ($parts[0] -eq 'CLOSETAB' -and [CpWin]::GetForegroundWindow() -eq $target) { [System.Windows.Forms.SendKeys]::SendWait('^w') }
    $pending = $stdin.ReadLineAsync()
  }
  $h = [CpWin]::GetForegroundWindow()
  if ($h -ne [IntPtr]::Zero) {
    [uint32]$procId = 0
    [CpWin]::GetWindowThreadProcessId($h, [ref]$procId) | Out-Null
    $name = (Get-Process -Id $procId).ProcessName
    $url = ''
    if ($name -and ($browsers -contains $name.ToLower())) {
      $edit = $AE::FromHandle($h).FindFirst([System.Windows.Automation.TreeScope]::Descendants, $editCond)
      # Skip while the address bar is being typed in, so half-typed text never closes a tab.
      if ($edit -and -not $edit.Current.HasKeyboardFocus) {
        $url = $edit.GetCurrentPropertyValue([System.Windows.Automation.ValuePattern]::ValueProperty)
      }
    }
    [Console]::Out.WriteLine((@{ hwnd = [long]$h; name = "$name"; url = "$url" } | ConvertTo-Json -Compress))
    [Console]::Out.Flush()
  }
  Start-Sleep -Milliseconds 800
}
