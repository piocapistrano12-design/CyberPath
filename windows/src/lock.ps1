# CyberPath study lock helper for Windows.
# Every 0.8 s it prints the front window's app name and, for browsers, the address bar text as one JSON line.
# It obeys two commands from CyberPath on stdin: "MIN <hwnd>" minimizes a window, "CLOSETAB <hwnd> <address>"
# presses Ctrl+W in it, but only while that window is in front and still shows that address.
# CyberPath decides what to block (src/logic.js); this script only looks and acts.
$ErrorActionPreference = 'Stop' # if these can't load, exit so CyberPath can tell the user
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class CpWin {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr l);
  public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
  // A Store app's window belongs to ApplicationFrameHost; the app itself owns a child window inside it.
  public static uint InnerPid(IntPtr h) {
    uint host = Pid(h), found = host;
    EnumChildWindows(h, (c, l) => { uint p = Pid(c); if (p != host) { found = p; return false; } return true; }, IntPtr.Zero);
    return found;
  }
}
"@
$ErrorActionPreference = 'SilentlyContinue'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$stdout = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $utf8)
$stdout.AutoFlush = $true
$browsers = 'chrome', 'msedge', 'brave', 'firefox', 'opera', 'vivaldi'
$AE = [System.Windows.Automation.AutomationElement]
$type = [System.Windows.Automation.ControlType]
$valueProp = [System.Windows.Automation.ValuePattern]::ValueProperty
$walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
$bars = @{} # window handle -> its address bar, so the search runs once per window

# The address bar is the first text field outside the web page (in Firefox, the box named urlbar-input). Pages are Document elements and are never searched,
# so a text field on a page can't be mistaken for the address.
function Find-AddressBar([IntPtr]$h) {
  $queue = New-Object System.Collections.Queue
  $queue.Enqueue($AE::FromHandle($h))
  for ($seen = 0; $queue.Count -and $seen -lt 600; $seen++) {
    $el = $queue.Dequeue()
    if ($null -eq $el) { continue }
    $t = $el.Current.ControlType
    if ($t -eq $type::Document) { continue }
    if ($t -eq $type::Edit -or $el.Current.AutomationId -eq 'urlbar-input') { return $el } # Firefox's bar is a combo box
    for ($c = $walker.GetFirstChild($el); $c; $c = $walker.GetNextSibling($c)) { $queue.Enqueue($c) }
  }
}

# Empty while the address bar is being typed in, so half-typed text never closes a tab.
function Get-Address([IntPtr]$h) {
  $key = [long]$h
  try { if ($bars[$key]) { $null = $bars[$key].Current.ControlType } } catch { $bars.Remove($key) }
  if (-not $bars[$key]) { $bars[$key] = Find-AddressBar $h }
  $bar = $bars[$key]
  if ($bar -and -not $bar.Current.HasKeyboardFocus) { return "$($bar.GetCurrentPropertyValue($valueProp))" }
  return ''
}

# Not [Console]::In: its ReadLineAsync waits for a whole line, which would stop this loop.
$stdin = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
$pending = $stdin.ReadLineAsync()
while ($true) {
  while ($pending.IsCompleted) {
    if ($pending.IsFaulted -or $null -eq $pending.Result) { exit 0 } # CyberPath closed the pipe
    $line = $pending.Result
    $parts = $line.Split(' ', 3)
    $target = [IntPtr][long]$parts[1]
    if ($parts[0] -eq 'MIN') { [CpWin]::ShowWindow($target, 6) | Out-Null }
    elseif ($parts[0] -eq 'CLOSETAB' -and [CpWin]::GetForegroundWindow() -eq $target -and $parts[2] -and (Get-Address $target) -ceq $parts[2]) {
      [System.Windows.Forms.SendKeys]::SendWait('^w')
    }
    $pending = $stdin.ReadLineAsync()
  }
  $h = [CpWin]::GetForegroundWindow()
  $name = ''; $url = ''
  if ($h -ne [IntPtr]::Zero) {
    $name = (Get-Process -Id ([CpWin]::Pid($h))).ProcessName
    if ($name -eq 'ApplicationFrameHost') { $name = (Get-Process -Id ([CpWin]::InnerPid($h))).ProcessName }
    if ($name -and ($browsers -contains $name.ToLower())) { $url = Get-Address $h }
  }
  # Always print, even with no front window: CyberPath restarts this script when it goes quiet.
  $stdout.WriteLine((@{ hwnd = [long]$h; name = "$name"; url = "$url" } | ConvertTo-Json -Compress))
  Start-Sleep -Milliseconds 800
}
