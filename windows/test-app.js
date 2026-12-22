// Runs the real app with Chromium's fake camera and checks what the logic tests can't. Run: npm run test:app
// With "lock" it checks the study lock instead (npm run test:lock, Windows only): it opens Paint and every installed
// browser, and CyberPath minimizes and closes them. Do not run that one while you are working on the PC.
const { app, BrowserWindow, session } = require("electron");
const { spawn, execFileSync } = require("child_process");
const assert = require("assert"), fs = require("fs"), os = require("os"), path = require("path");

const lockTest = process.argv.includes("lock");
app.setPath("userData", fs.mkdtempSync(path.join(os.tmpdir(), "cyberpath-test-"))); // never the user's own data
app.commandLine.appendSwitch("use-fake-device-for-media-stream");
app.commandLine.appendSwitch("mute-audio");
require("./src/main.js");

const sleep = ms => new Promise(r => setTimeout(r, ms));
let win;
const js = code => win.webContents.executeJavaScript(code);
const text = id => js(`document.getElementById("${id}").textContent`);
async function until(what, check, seconds = 30) {
  for (let i = 0; i < seconds * 4; i++) { if (await check()) { console.log("ok:", what); return; } await sleep(250); }
  throw new Error("timed out: " + what + "\n" + await js("document.getElementById('focus').innerText"));
}
const click = id => js(`document.getElementById("${id}").click()`);
const events = () => text("events");

async function run() {
  await app.whenReady();
  await until("window opens", () => (win = BrowserWindow.getAllWindows()[0]) && !win.webContents.isLoading());
  const errors = [];
  win.webContents.on("console-message", e => { if (e.level === "error") errors.push(e.message); });

  await js(`window.opened = 0; const g = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
    navigator.mediaDevices.getUserMedia = async c => { if (window.noCamera) throw new DOMException("", "NotFoundError"); window.opened++; return window.cam = await g(c); }; 0`);
  if (lockTest) {
    await click("toggle");
    await until("session starts", async () => /Session started/.test(await events()));
    await windowsLock();
    return console.log("Lock test passed");
  }

  for (const tab of ["tasks", "quiz", "reminders", "links", "focus"]) {
    await js(`document.querySelector('[data-tab=${tab}]').click()`);
    assert(await js(`!document.getElementById("${tab}").hidden && document.getElementById("${tab}").innerText.length > 50`), tab + " tab is empty");
  }
  console.log("ok: five tabs");

  assert.strictEqual(await js(`navigator.mediaDevices.getUserMedia({ audio: true }).then(() => "allowed", e => e.name)`), "NotAllowedError");
  console.log("ok: microphone refused");

  await click("remindOn");
  assert(/Reminders on/.test(await text("remindMsg")));
  await click("remindOff");
  assert.strictEqual(await text("remindMsg"), "Reminders are off.");
  console.log("ok: reminders turn on and off");

  // Progress from another device: added once it is valid, refused otherwise.
  await click("moveProgress");
  const own = await js(`document.getElementById("moveText").value`);
  await js(`document.getElementById("moveText").value = "hello"; 0`); await click("moveImport");
  assert(/not CyberPath progress/.test(await text("moveMsg")));
  await js(`document.getElementById("moveText").value = ${JSON.stringify(JSON.stringify({ ...JSON.parse(own), doneTasks: ["setup.aid"], bestQuizScore: 7, missedQuestions: ["Which port does HTTPS use by default?"] }))}; 0`);
  await click("moveImport"); await click("moveDone");
  assert(/^1 of/.test(await text("taskCount")) && /Best 7/.test(await text("quizBox")) && /missed questions \(1\)/.test(await text("quizBox")));
  console.log("ok: progress moves in, missed questions can be practised");

  // Two starts at once must open one camera.
  await js("window.opened = 0");
  await click("toggle"); win.webContents.send("toggle");
  await until("session starts", async () => /Session started/.test(await events()));
  assert.strictEqual(await js("window.opened"), 1, "one camera stream");
  await until("Away when nobody is there", async () => await text("statusWord") === "Away");
  assert.strictEqual(await js("Object.keys(localStorage).filter(k => k.startsWith('focus-')).reduce((s, k) => s + +localStorage[k], 0)"), 0, "no focus time for an empty chair");
  assert(await js(`document.getElementById("toggle").disabled`), "locked before 2 h");
  win.close(); await sleep(500);
  assert(win.isVisible(), "a locked window stays open");
  console.log("ok: no time counted, close blocked");

  await js("window.realUpdate = Logic.FocusState.prototype.update; Logic.FocusState.prototype.update = function () { this.focusedSeconds = 1500; return null; }; 0");
  await until("25 minutes earn a break", async () => await text("break") === "Take a 5 min break");
  await js("Logic.FocusState.prototype.update = window.realUpdate; 0");
  await click("break");
  await sleep(11500); // longer than the 10 s that would sound the alarm
  assert.strictEqual(await text("statusWord"), "Break");
  assert(await js(`document.getElementById("toggle").disabled`), "a break keeps the lock");
  await click("break");
  assert(/Break in \d+ min/.test(await text("break")));
  await until("tracking resumes after the break", async () => await text("statusWord") === "Away");

  await click("emergency");
  const type = t => js(`{ const i = document.getElementById("exitText"); i.value = ${JSON.stringify(t)}; i.dispatchEvent(new Event("input")); } document.getElementById("exitStart").disabled`);
  assert(await type("let me out"), "a wrong sentence does nothing");
  assert(!await type("I am ending my study session early"));
  await click("exitStart");
  await until("emergency exit counts down", async () => /session ends in 1:/.test(await text("emergency")));
  await click("emergency");
  assert.strictEqual(await text("emergency"), "Emergency exit");
  assert(await js(`document.getElementById("toggle").disabled`), "still locked after changing your mind");
  await click("emergency"); await type("I am ending my study session early");
  await js("window.realNow = Date.now; 0"); await click("exitStart");
  await js("Date.now = () => window.realNow() + 121000; 0"); // skip the 2 minutes
  await until("emergency exit ends the session", async () => await text("statusWord") === "Off");
  await js("Date.now = window.realNow; 0");
  assert(!fs.existsSync(path.join(app.getPath("userData"), "session-lock")), "nothing reopens the app after an emergency exit");
  await click("toggle");
  await until("a new session locks again", () => js(`!document.getElementById("emergency").hidden`));

  // Frames must keep coming while the window is minimized behind a lesson.
  win.minimize(); await sleep(8000);
  assert(!/Camera stopped/.test(await events()), "tracking continues while minimized");
  win.restore();
  console.log("ok: tracks while minimized");

  await js("window.noCamera = true; window.cam.getTracks().forEach(t => t.stop()); 0");
  await until("camera failure noticed", async () => /Camera stopped/.test(await events()));
  await js("window.noCamera = false; 0");
  await until("camera reconnects", async () => /Camera is back/.test(await events()));

  await js("window.noCamera = true; window.cam.getTracks().forEach(t => t.stop()); 0");
  await until("Stop unlocks after 1 minute without a camera", () => js(`!document.getElementById("toggle").disabled`), 90);
  await click("toggle");
  await until("session stops", async () => await text("statusWord") === "Off");
  assert(!fs.existsSync(path.join(app.getPath("userData"), "session-lock")), "nothing reopens the app after a normal stop");
  // MediaPipe tries to send usage statistics to Google; the page's security policy blocks that, which logs an error.
  assert.deepStrictEqual(errors.filter(e => !/odml\.pa\.googleapis\.com|TensorFlow|XNNPACK|gl_context|GL version|INFO:/.test(e)), [], "page errors");
  win.close(); await sleep(500);
  assert(!win.isVisible() && !win.isDestroyed(), "closing keeps it in the tray");
  console.log("App test passed");
}

const ps = cmd => execFileSync("powershell.exe", ["-NoProfile", "-Command", cmd], { encoding: "utf8", timeout: 60000 }).trim();
async function windowsLock() {
  const shot = name => { // for the build artifacts
    const file = path.join(process.env.SHOTS || os.tmpdir(), name + ".png");
    ps(`Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; [Drawing.Graphics]::FromImage($i).CopyFromScreen(0,0,0,0,$i.Size); $i.Save('${file}')`);
  };
  spawn("mspaint.exe", { detached: true, stdio: "ignore" }).unref();
  await until("blocked app is reported", async () => /mspaint is blocked/.test(await events()), 60).finally(() => shot("app"));
  await sleep(1000);
  assert.strictEqual(ps(`Add-Type 'using System;using System.Runtime.InteropServices;public class M{[DllImport("user32.dll")]public static extern bool IsIconic(IntPtr h);}'; [M]::IsIconic((Get-Process mspaint | Where-Object MainWindowHandle)[0].MainWindowHandle)`), "True", "mspaint is minimized");
  console.log("ok: blocked app is minimized");
  ps("Stop-Process -Name mspaint -Force");

  const browsers = {
    chrome: ["C:/Program Files/Google/Chrome/Application/chrome.exe", d => ["--no-first-run", "--no-default-browser-check", "--user-data-dir=" + d]],
    msedge: ["C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", d => ["--no-first-run", "--user-data-dir=" + d]],
    firefox: ["C:/Program Files/Mozilla Firefox/firefox.exe", d => ["-no-remote", "-profile", d]],
  };
  // A study page whose first text field names a blocked site: it must stay open.
  const http = require("http").createServer((_q, r) => r.setHeader("content-type", "text/html").end(
    '<title>study</title><input value="www.reddit.com" style="font-size:40px"><textarea>unsaved notes</textarea>'));
  await new Promise(r => http.listen(0, "127.0.0.1", r));
  const study = `http://127.0.0.1:${http.address().port}/`;
  const count = async () => (await js("window.notes.length"));
  await js(`window.notes = []; window.api.on("lock-event", t => window.notes.push(t)); 0`);
  for (const [name, [exe, args]] of Object.entries(browsers)) {
    if (!fs.existsSync(exe)) { console.log("skipped, not installed:", name); continue; }
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), name + "-"));
    // Firefox opens a welcome dialog over the page on first run.
    if (name === "firefox") fs.writeFileSync(path.join(dir, "user.js"), ["browser.preonboarding.enabled", "browser.aboutwelcome.enabled",
      "datareporting.policy.dataSubmissionEnabled"].map(k => `user_pref("${k}", false);\n`).join("") + 'user_pref("termsofuse.bypassNotification", true);\n');
    const titles = () => ps(`(Get-Process ${name} -ErrorAction SilentlyContinue | Where-Object MainWindowTitle).MainWindowTitle`);
    spawn(exe, [...args(dir), study], { detached: true, stdio: "ignore" }).unref();
    await until(name + " opens the study page", () => /study/.test(titles()), 60);
    await sleep(6000); shot(name + "-study");
    assert(/study/.test(titles()), name + ": the study page stays open");
    assert.strictEqual(await count(), 0, name + ": nothing closed, got " + await js("window.notes.join()"));
    console.log("ok:", name, "keeps the study page");
    // Like a person: new tab, type the address, Enter.
    ps("Add-Type -AssemblyName System.Windows.Forms; $k=[Windows.Forms.SendKeys]; $k::SendWait('^t'); Start-Sleep 2; $k::SendWait('https://example.com/{ENTER}')");
    await until(name + " tab on another site is closed", async () => /Closed example.com/.test(await js("window.notes.join()")), 40).finally(() => shot(name + "-blocked"));
    await sleep(3000);
    assert(/study/.test(titles()), name + ": only the blocked tab closed, now: " + titles());
    console.log("ok:", name, "closes only the blocked tab");
    ps(`Stop-Process -Name ${name} -Force -ErrorAction SilentlyContinue`);
    await js("window.notes.length = 0; 0");
  }
  http.close();

  ps("Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*-File*lock.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }");
  await until("a dead lock helper is reported", async () => /study lock stopped and is restarting/.test(await events()));
  spawn("mspaint.exe", { detached: true, stdio: "ignore" }).unref();
  await until("the restarted helper blocks again", async () => /mspaint is blocked/.test(await js("window.notes.join()")), 60);
  ps("Stop-Process -Name mspaint -Force");
}

// Without this file the relaunch watcher has nothing to reopen.
const finish = code => { fs.rmSync(path.join(app.getPath("userData"), "session-lock"), { force: true }); app.exit(code); };
run().then(() => finish(0), e => { console.error(e); finish(1); });
