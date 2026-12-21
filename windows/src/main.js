// CyberPath for Windows: main process. Window, tray status, close lock, relaunch watcher and study lock.
const { app, BrowserWindow, Tray, Menu, ipcMain, shell, session, nativeImage } = require("electron");
const { spawn } = require("child_process");
const fs = require("fs");
const path = require("path");
const { Rules } = require("./logic.js");

const isWin = process.platform === "win32";
if (!app.requestSingleInstanceLock()) app.exit(0);
app.setAppUserModelId("local.cyberpath.app"); // Windows needs this for notifications

let win, tray;
let state = { status: "Off", running: false, stopLocked: false, today: "0 h 0 m", hint: "" };
let quitting = false, systemQuit = false;

// Relaunch guard: while a locked session runs, a watcher process reopens CyberPath if it is killed
// (Task Manager), and the session resumes. The file holds today's date so the lock ends at midnight.
const lockFile = path.join(app.getPath("userData"), "session-lock");
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; };
const lockedToday = () => { try { return fs.readFileSync(lockFile, "utf8") === today(); } catch { return false; } };
let watcherStarted = false;

function armRelaunch() {
  fs.mkdirSync(path.dirname(lockFile), { recursive: true });
  fs.writeFileSync(lockFile, today());
  if (watcherStarted || !isWin) return;
  watcherStarted = true;
  const q = s => s.replace(/'/g, "''"); // PowerShell single-quote escaping
  const exe = process.env.PORTABLE_EXECUTABLE_FILE || process.execPath;
  const script = `Wait-Process -Id ${process.pid}; ` +
    `if ((Get-Content -LiteralPath '${q(lockFile)}' -ErrorAction SilentlyContinue) -eq (Get-Date -Format 'yyyy-MM-dd')) { Start-Process -FilePath '${q(exe)}' }`;
  spawn("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", script],
    { detached: true, stdio: "ignore", windowsHide: true }).unref();
}
function disarmRelaunch() { try { fs.unlinkSync(lockFile); } catch {} }

function createWindow() {
  win = new BrowserWindow({
    width: 1180, height: 820, minWidth: 900, minHeight: 700,
    backgroundColor: "#000000", title: "CyberPath", autoHideMenuBar: true,
    icon: path.join(__dirname, "icon.png"),
    show: !process.argv.includes("--hidden") || lockedToday(),
    webPreferences: { preload: path.join(__dirname, "preload.js"), backgroundThrottling: false }, // keep tracking while hidden
  });
  win.loadFile(path.join(__dirname, "index.html"));
  win.on("close", e => {
    if (systemQuit) return;
    if (state.stopLocked) { e.preventDefault(); shell.beep(); win.webContents.send("blocked", state.hint); return; }
    if (!quitting) { e.preventDefault(); win.hide(); } // keeps running in the tray, like the Mac menu bar
  });
  // Windows is shutting down or signing out: never block it, never reopen.
  win.on("query-session-end", () => { systemQuit = true; disarmRelaunch(); });
  win.on("session-end", () => { systemQuit = true; disarmRelaunch(); });
}

function show() { win.show(); win.focus(); }

function updateTray() {
  if (!tray) return;
  tray.setToolTip(`CyberPath: ${state.status}`);
  tray.setContextMenu(Menu.buildFromTemplate([
    { label: `Status: ${state.status}`, enabled: false },
    { label: `Today: ${state.today} focused`, enabled: false },
    { type: "separator" },
    { label: state.running ? "Stop session" : "Start focus session", enabled: !state.stopLocked,
      click: () => win.webContents.send("toggle") },
    ...(state.stopLocked ? [{ label: state.hint, enabled: false }] : []),
    { label: "Open CyberPath", click: show },
    { type: "separator" },
    { label: "Quit CyberPath", enabled: !state.stopLocked, click: () => { quitting = true; app.quit(); } },
  ]));
}

// Study lock: lock.ps1 reports the front app and browser address; the rules decide; lock.ps1 acts.
let helper = null, allowedApps = new Set(), allowedSites = new Set(), lastNote = {};
function note(text) {
  if (Date.now() - (lastNote[text] || 0) < 3000) return;
  lastNote[text] = Date.now();
  win.webContents.send("lock-event", text);
}
function startLock() {
  if (!isWin || helper) return;
  const script = path.join(__dirname, "lock.ps1");
  helper = spawn("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script], { windowsHide: true });
  let buf = "";
  helper.stdout.on("data", d => {
    buf += d;
    let i;
    while ((i = buf.indexOf("\n")) >= 0) {
      const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
      let w; try { w = JSON.parse(line); } catch { continue; }
      if (Rules.blocks(w.name, allowedApps)) {
        helper.stdin.write(`MIN ${w.hwnd}\n`);
        note(`${w.name} is blocked during your study session.`);
      } else if (Rules.browsers.has(w.name.toLowerCase()) && !Rules.allows(w.url, allowedSites)) {
        helper.stdin.write(`CLOSETAB ${w.hwnd}\n`);
        note(`Closed ${Rules.clean(w.url)}. Only study sites can be open during a session.`);
      }
    }
  });
  helper.on("exit", () => { helper = null; });
}
function stopLock() { if (helper) { helper.stdin.end(); helper.kill(); helper = null; } }

ipcMain.on("state", (_e, s) => {
  const changed = JSON.stringify(s) !== JSON.stringify(state); // rebuilding the tray menu 4 times a second would make it flicker
  state = s;
  if (changed) updateTray();
});
ipcMain.on("lock-config", (_e, c) => { allowedApps = Rules.list(c.apps); allowedSites = Rules.list(c.sites); });
ipcMain.on("lock-start", () => startLock());
ipcMain.on("lock-stop", () => stopLock());
ipcMain.on("arm", () => armRelaunch());
ipcMain.on("disarm", () => disarmRelaunch());
ipcMain.on("attention", () => { win.flashFrame(true); setTimeout(() => win.flashFrame(false), 10000); });
ipcMain.on("open", (_e, url) => { if (/^https?:\/\//.test(url)) shell.openExternal(url); });
ipcMain.on("login-item", (_e, on) => app.setLoginItemSettings({ openAtLogin: on, args: ["--hidden"] }));
ipcMain.handle("locked-today", () => lockedToday());

app.on("second-instance", show);
app.on("before-quit", e => {
  if (state.stopLocked && !systemQuit) { e.preventDefault(); show(); win.webContents.send("blocked", state.hint); return; }
  quitting = true;
  stopLock();
});

app.whenReady().then(() => {
  // Only the camera may be requested; frames stay in this app and are never saved or sent.
  session.defaultSession.setPermissionRequestHandler((_wc, perm, cb) => cb(perm === "media"));
  createWindow();
  tray = new Tray(nativeImage.createFromPath(path.join(__dirname, "icon.png")).resize({ width: 16, height: 16 }));
  tray.on("click", show);
  updateTray();
});
