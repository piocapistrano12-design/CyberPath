// CyberPath for Windows: the page. Focus tracking with the camera, plus Tasks, Exercises, Reminders and Links.
import { FaceLandmarker, FilesetResolver } from "../node_modules/@mediapipe/tasks-vision/vision_bundle.mjs";

const { PHASES, LINKS, QUIZ, REMINDERS } = window.CyberData;
const { DAILY_GOAL, CAMERA_LOST_AFTER, FocusState, CameraWatch, lockHolds, BREAK_EVERY, BREAK_LENGTH, breaksLeft, streak, mergeProgress, QUIZ_ROUND, EXIT_SENTENCE, EXIT_WAIT, exitConfirmed, Rules, klaxonSamples, poseFromMatrix, hoursMinutes } = window.Logic;
const api = window.api || { send() {}, on() {}, lockedToday: async () => false, isWindows: false }; // plain browser preview
const $ = id => document.getElementById(id);
const store = {
  get: (k, d) => { const v = localStorage.getItem(k); return v === null ? d : JSON.parse(v); },
  set: (k, v) => localStorage.setItem(k, JSON.stringify(v)),
};
const dayKey = d => `focus-${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
const secondsOn = d => store.get(dayKey(d), 0);
const daysAgo = n => { const d = new Date(); d.setDate(d.getDate() - n); return d; };
const weekSeconds = () => [0, 1, 2, 3, 4, 5, 6].reduce((s, n) => s + secondsOn(daysAgo(n)), 0);
const timeHM = d => d.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" });

// ---------- Tabs ----------
document.querySelectorAll("nav button").forEach(b => b.onclick = () => {
  document.querySelectorAll("nav button").forEach(x => x.setAttribute("aria-selected", x === b));
  document.querySelectorAll(".tab").forEach(s => s.hidden = s.id !== b.dataset.tab);
});

// ---------- Alerts ----------
let audio;
function klaxon() {
  audio = audio || new AudioContext();
  const data = klaxonSamples(audio.sampleRate);
  const buf = audio.createBuffer(1, data.length, audio.sampleRate);
  buf.copyToChannel(data, 0);
  const src = audio.createBufferSource(); src.buffer = buf; src.connect(audio.destination); src.start();
}
function chime() {
  audio = audio || new AudioContext();
  const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime;
  o.frequency.setValueAtTime(880, t); o.frequency.setValueAtTime(1320, t + 0.15);
  g.gain.setValueAtTime(0.3, t); g.gain.exponentialRampToValueAtTime(0.001, t + 0.8);
  o.connect(g).connect(audio.destination); o.start(t); o.stop(t + 0.8);
}
// harsh: the klaxon for leaving or looking away; gentle chime for good news like a reached goal.
function fire(text, harsh = true) {
  harsh ? klaxon() : chime();
  api.send("attention");
  new Notification("CyberPath focus", { body: text, silent: true });
}

// ---------- Focus tracker ----------
const HINTS = {
  Off: "Start a session before you play a lesson video.",
  Focused: "You are at the screen. Focus time is counting.",
  Distracted: "Your head has been turned away for a while.",
  Away: "No one is in front of the camera. Focus time is paused.",
  Break: "Alarms are off and focus time is paused.",
};
const ICONS = { Off: "\u263E", Focused: "\u25C9", Distracted: "\u26A0", Away: "?", Break: "\u2016" };
const COLORS = { Off: "var(--muted)", Focused: "var(--ok)", Distracted: "var(--warn)", Away: "var(--critical)", Break: "var(--accent)" };
const LEVEL_COLORS = { INFO: "var(--muted)", MED: "var(--warn)", HIGH: "var(--critical)" };

const T = { status: "Off", banner: null, cameraError: null, cameraLost: false, cameraSilent: 0, lockDay: null, exitAt: null, breakEnd: null, breaksUsed: 0, events: [], since: null, today: secondsOn(new Date()) };
let fsm, landmarker, stream, timer, watch, lastFrames, lastRetry, starting = false, lastPose = { yaw: 0, pitch: 0 };

const lockOn = () => store.get("studyLock", true);
const stopLocked = () => lockHolds({ running: T.status !== "Off", lockOn: lockOn(), lockDay: T.lockDay, day: dayKey(new Date()), seconds: T.today, cameraSilent: T.cameraSilent });
const unlockHint = () => `Stop unlocks after 2 h of focus today (${hoursMinutes(DAILY_GOAL - T.today)} left).`;

function log(level, text) {
  T.events.unshift({ time: new Date(), level, text });
  T.events.length = Math.min(T.events.length, 6);
}

async function loadLandmarker() {
  const vision = await FilesetResolver.forVisionTasks("../node_modules/@mediapipe/tasks-vision/wasm");
  return FaceLandmarker.createFromOptions(vision, {
    baseOptions: { modelAssetPath: "../models/face_landmarker.task" },
    runningMode: "VIDEO", numFaces: 1, outputFacialTransformationMatrixes: true,
  });
}

const openCamera = () => navigator.mediaDevices.getUserMedia({ video: { width: 640, height: 480 } });
const closeCamera = () => { if (stream) stream.getTracks().forEach(t => t.stop()); stream = null; $("video").srcObject = null; };

async function start() {
  if (starting || T.status !== "Off") return; // the tray and the button can both ask while the camera is still opening
  starting = true;
  T.cameraError = null; render();
  try { await openSession(); } finally { starting = false; render(); }
}

async function openSession() {
  try {
    stream = await openCamera();
  } catch (e) {
    T.cameraError = e.name === "NotFoundError" ? "No camera found."
      : e.name === "NotReadableError" ? "The camera is in use by another app. Close that app and try again."
      : "Camera access is off. Turn it on in Settings > Privacy & security > Camera > Let desktop apps access your camera.";
    return;
  }
  const video = $("video");
  try {
    video.srcObject = stream; await video.play();
    landmarker = landmarker || await loadLandmarker();
  } catch (e) {
    closeCamera();
    T.cameraError = "Face tracking could not start: " + e.message;
    return;
  }
  fsm = new FocusState();
  const b = store.get("baseline", null);
  if (b) { fsm.baselineYaw = b[0]; fsm.baselinePitch = b[1]; }
  watch = new CameraWatch(Date.now() / 1000); lastFrames = -1;
  T.breakEnd = null; T.breaksUsed = 0;
  T.cameraLost = false; T.cameraSilent = 0; T.today = secondsOn(new Date());
  T.status = "Focused"; T.since = new Date(); log("INFO", "Session started");
  applyLock();
  timer = setInterval(tick, 250); // 4 checks a second is plenty
}

// Matches the study lock to its checkbox, when a session starts or the box is changed during one.
function applyLock() {
  if (!lockOn()) { api.send("lock-stop"); api.send("disarm"); return; }
  T.lockDay = dayKey(new Date());
  api.send("lock-config", { apps: store.get("allowedApps", Rules.defaultApps), sites: store.get("allowedSites", Rules.defaultSites) });
  api.send("lock-start");
  if (T.today < DAILY_GOAL) api.send("arm");
}

// No new frames: stop counting, say so once, and try to open the camera again every 5 s.
function cameraLost(now) {
  if (!T.cameraLost) {
    T.cameraLost = true; T.status = "Away"; lastRetry = now;
    T.cameraError = "The camera stopped working. Focus time is paused while CyberPath tries to reconnect. If it stays off for 1 minute, Stop unlocks.";
    T.banner = null; log("HIGH", "Camera stopped"); fire("The camera stopped working. Focus time is paused.");
  } else if (now - lastRetry >= 5) {
    lastRetry = now; reconnect();
  }
  render();
}

let reconnecting = false;
async function reconnect() {
  if (reconnecting) return;
  reconnecting = true;
  try {
    if (stream) stream.getTracks().forEach(t => t.stop());
    const fresh = await openCamera();
    if (T.status === "Off") { fresh.getTracks().forEach(t => t.stop()); return; } // stopped meanwhile
    stream = fresh; $("video").srcObject = stream; await $("video").play();
    landmarker = landmarker || await loadLandmarker();
  } catch {} // still gone; the next try is in 5 s
  finally { reconnecting = false; }
}

function tick() {
  const video = $("video"), now = Date.now() / 1000;
  if (T.breakEnd) { // nobody has to be at the screen; the camera check starts fresh afterwards
    watch = new CameraWatch(now); T.cameraSilent = 0;
    if (now >= T.breakEnd) { endBreak(); T.banner = "Break is over. Back to the lesson."; fire(T.banner, false); }
    return render();
  }
  let r = null;
  const frames = video.getVideoPlaybackQuality().totalVideoFrames; // currentTime keeps running after a camera dies
  if (landmarker && video.readyState >= 2 && frames !== lastFrames) {
    lastFrames = frames;
    try { r = landmarker.detectForVideo(video, performance.now()); watch.frame(now); }
    catch (e) { console.error(e); landmarker = null; } // reconnect() loads a new one
  }
  T.cameraSilent = watch.silent(now);
  if (T.cameraSilent >= CAMERA_LOST_AFTER) return cameraLost(now);
  if (!r) return;
  if (T.cameraLost) { T.cameraLost = false; T.cameraError = null; log("INFO", "Camera is back"); }
  let sample = null;
  const m = r.facialTransformationMatrixes && r.facialTransformationMatrixes[0];
  if (m) { lastPose = poseFromMatrix(m.data); sample = lastPose; }
  const before = fsm.focusedSeconds, prev = T.status;
  const alert = fsm.update(sample, now);
  const k = dayKey(new Date());
  store.set(k, store.get(k, 0) + fsm.focusedSeconds - before);
  T.status = fsm.status;
  if (T.status !== prev) log(T.status === "Away" ? "HIGH" : T.status === "Distracted" ? "MED" : "INFO", T.status);
  const wasUnder = T.today < DAILY_GOAL;
  T.today = secondsOn(new Date());
  if (wasUnder && T.today >= DAILY_GOAL) { // fires once, the moment today's 2 h is reached
    T.banner = "Goal reached: 2 h of focus today.";
    api.send("disarm");
    fire(T.banner, false);
  }
  if (alert) { T.banner = alert; fire(alert); }
  else if (T.status === "Focused" && T.banner && T.banner.startsWith("You")) T.banner = null;
  render();
}

function takeBreak() {
  if (T.breakEnd || T.cameraLost || !fsm || breaksLeft(fsm.focusedSeconds, T.breaksUsed) < 1) return;
  T.breaksUsed++; T.breakEnd = Date.now() / 1000 + BREAK_LENGTH; T.status = "Break"; T.banner = null;
  log("INFO", "Break started"); render();
}
function endBreak() {
  T.breakEnd = null; T.status = "Focused"; T.banner = null;
  fsm.restart(Date.now() / 1000); log("INFO", "Break over"); render();
}

function stop() {
  clearInterval(timer);
  closeCamera();
  T.status = "Off"; T.banner = null; T.since = null; T.exitAt = null; T.breakEnd = null; T.cameraError = null; T.cameraLost = false;
  api.send("lock-stop"); api.send("disarm");
  render();
}

function calibrate() {
  store.set("baseline", [lastPose.yaw, lastPose.pitch]);
  if (fsm) { fsm.baselineYaw = lastPose.yaw; fsm.baselinePitch = lastPose.pitch; }
  T.banner = "Calibrated: this pose now counts as focused."; render();
}

// Emergency exit
$("exitSentence").textContent = EXIT_SENTENCE;
$("emergency").onclick = () => {
  if (T.exitAt) { T.exitAt = null; log("INFO", "Emergency exit cancelled"); return render(); }
  $("exitText").value = ""; $("exitStart").disabled = true; $("exitDialog").showModal();
};
$("exitText").oninput = () => { $("exitStart").disabled = !exitConfirmed($("exitText").value); };
$("exitCancel").onclick = () => $("exitDialog").close();
$("exitForm").onsubmit = () => {
  if (!stopLocked() || !exitConfirmed($("exitText").value)) return;
  T.exitAt = Date.now() + EXIT_WAIT * 1000; log("MED", "Emergency exit started"); render();
};
setInterval(() => {
  if (!T.exitAt) return;
  if (!stopLocked()) { T.exitAt = null; return render(); } // the lock ended by itself meanwhile
  if (Date.now() >= T.exitAt) { log("MED", "Session ended with the emergency exit"); stop(); }
}, 1000);

const toggle = () => { if (T.status === "Off") start(); else if (!stopLocked()) stop(); };
$("toggle").onclick = toggle;
$("calibrate").onclick = calibrate;
$("break").onclick = () => T.breakEnd ? endBreak() : takeBreak();
$("testAlarm").onclick = klaxon;
$("lockOn").checked = lockOn();
$("lockOn").onchange = e => { store.set("studyLock", e.target.checked); if (T.status !== "Off") applyLock(); render(); };
api.on("toggle", toggle);
api.on("blocked", hint => { T.banner = hint; render(); });
api.on("lock-problem", text => { T.banner = text; log("MED", text); render(); });
api.on("lock-event", text => { T.banner = text; log("MED", text); fire(text); render(); });

// Allowed apps and sites
$("editAllowed").onclick = () => {
  $("appsRaw").value = store.get("allowedApps", Rules.defaultApps);
  $("sitesRaw").value = store.get("allowedSites", Rules.defaultSites);
  $("allowed").showModal();
};
$("resetSites").onclick = () => { $("sitesRaw").value = Rules.defaultSites; };
$("doneAllowed").onclick = () => {
  store.set("allowedApps", $("appsRaw").value); store.set("allowedSites", $("sitesRaw").value);
  api.send("lock-config", { apps: $("appsRaw").value, sites: $("sitesRaw").value });
  $("allowed").close();
};

function renderWeek() {
  const rows = [];
  for (let n = 6; n >= 0; n--) {
    const d = daysAgo(n), s = n === 0 ? T.today : secondsOn(d), on = Math.min(12, Math.floor(s / 900));
    const bars = Array.from({ length: 12 }, (_, i) => `<i class="${i < on ? "on" : ""} ${i === 7 ? "goal" : ""}"></i>`).join("");
    rows.push(`<div class="day ${n === 0 ? "today" : ""} ${s >= DAILY_GOAL ? "met" : ""}"><span>${d.toLocaleDateString([], { weekday: "short" })}</span><span class="bars">${bars}</span><span class="muted">${hoursMinutes(s)}</span></div>`);
  }
  $("week").innerHTML = rows.join("");
  const n = streak(back => back === 0 ? T.today : secondsOn(daysAgo(back)));
  $("streak").textContent = n ? `Streak: ${n} ${n === 1 ? "day" : "days"} in a row with 2 h.` : "Reach 2 h today to start a streak.";
}

function render() {
  const s = T.status, color = COLORS[s], running = s !== "Off", locked = stopLocked();
  const alarm = s === "Away" || s === "Distracted";
  const tag = $("sessionTag");
  tag.style.color = running ? "var(--accent)" : "var(--muted)";
  tag.querySelector("b").textContent = running ? "Session on" : "No session";
  $("since").textContent = T.since ? `since ${timeHM(T.since)}` : "";
  $("lockIcon").hidden = !locked; $("lockIcon").title = unlockHint();
  $("statusIcon").textContent = ICONS[s]; $("statusIcon").style.color = color;
  $("statusWord").textContent = s; $("statusWord").style.color = running ? color : "#fff";
  $("statusPanel").classList.toggle("alarm", alarm);
  $("statusPanel").style.borderColor = alarm ? color : "";
  $("hint").textContent = T.cameraLost ? "Focus time is paused." : HINTS[s] + (s === "Break" && lockOn() ? " The study lock stays on." : "");
  const b = $("banner");
  b.hidden = !T.banner; b.textContent = T.banner ? (alarm ? "\u26D4 " : "") + T.banner : "";
  b.classList.toggle("alarm", alarm); b.style.background = alarm ? color : "";
  $("cameraError").hidden = !T.cameraError; $("cameraError").textContent = T.cameraError || "";
  $("toggle").textContent = running ? "Stop session" : "Start focus session";
  $("toggle").disabled = locked || starting;
  $("calibrate").disabled = !running || s === "Break";
  const clock = sec => `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, "0")}`;
  $("break").hidden = !running;
  if (running) {
    const ready = breaksLeft(fsm.focusedSeconds, T.breaksUsed) > 0;
    $("break").disabled = !T.breakEnd && (!ready || T.cameraLost);
    $("break").textContent = T.breakEnd ? `End break (${clock(Math.max(0, Math.ceil(T.breakEnd - Date.now() / 1000)))} left)`
      : ready ? "Take a 5 min break"
      : `Break in ${Math.ceil((BREAK_EVERY * (T.breaksUsed + 1) - fsm.focusedSeconds) / 60)} min of focus`;
  }
  $("unlockHint").hidden = !locked; $("unlockHint").textContent = unlockHint();
  const left = T.exitAt ? Math.max(0, Math.ceil((T.exitAt - Date.now()) / 1000)) : 0;
  $("emergency").hidden = !locked;
  $("emergency").textContent = T.exitAt ? `Keep studying (session ends in ${clock(left)})` : "Emergency exit";
  $("todayFig").textContent = hoursMinutes(T.today);
  $("todayBar").style.width = Math.min(100, T.today / DAILY_GOAL * 100) + "%";
  $("todayCap").textContent = T.today >= DAILY_GOAL ? "2 h daily goal reached" : `of your 2 h daily goal · ${hoursMinutes(DAILY_GOAL - T.today)} left`;
  const w = weekSeconds();
  $("weekFig").textContent = hoursMinutes(w);
  $("weekBar").style.width = Math.min(100, w / (15 * 3600) * 100) + "%";
  document.querySelectorAll("#lockPanel input, #lockPanel button").forEach(x => x.disabled = locked);
  $("video").hidden = !running; $("camOff").hidden = running; $("camTip").hidden = !running;
  renderWeek();
  $("eventsPanel").hidden = T.events.length === 0;
  $("events").innerHTML = T.events.map(e =>
    `<div class="ev"><span class="mono muted">${timeHM(e.time)}</span><span class="tag" style="color:${LEVEL_COLORS[e.level]}"><i></i><b>${e.level}</b></span><span></span></div>`).join("");
  $("events").querySelectorAll(".ev > span:last-child").forEach((el, i) => el.textContent = T.events[i].text);
  api.send("state", { status: s, running, stopLocked: locked, today: hoursMinutes(T.today), hint: unlockHint() });
}

// ---------- Tasks ----------
const done = () => new Set(store.get("doneTasks", []));
function renderTasks() {
  const d = done(), all = PHASES.flatMap(p => p.tasks), count = all.filter(x => d.has(x.id)).length;
  $("taskCount").textContent = `${count} of ${all.length} roadmap tasks done`;
  $("taskBar").style.width = (count / all.length * 100) + "%";
  const now = PHASES.find(p => p.tasks.some(x => !d.has(x.id)));
  $("nowTag").hidden = !now; if (now) $("nowTag").querySelector("b").textContent = `Now: ${now.title}`;
  $("phases").innerHTML = "";
  for (const p of PHASES) {
    const here = p.tasks.filter(x => d.has(x.id)).length;
    const panel = document.createElement("div"); panel.className = "panel phase";
    const h = document.createElement("h2");
    h.textContent = `${p.title} · ${p.dates}`;
    const tag = document.createElement("span"); tag.className = "tag";
    tag.style.color = here === p.tasks.length ? "var(--ok)" : "var(--muted)";
    tag.innerHTML = `<i></i><b>${here}/${p.tasks.length}</b>`;
    h.append(tag); panel.append(h);
    for (const task of p.tasks) {
      const row = document.createElement("label"); row.className = "task" + (d.has(task.id) ? " done" : "");
      const cb = document.createElement("input"); cb.type = "checkbox"; cb.checked = d.has(task.id);
      cb.onchange = () => { const s = done(); cb.checked ? s.add(task.id) : s.delete(task.id); store.set("doneTasks", [...s]); renderTasks(); };
      const span = document.createElement("span"); span.textContent = task.title;
      row.append(cb, span);
      if (task.url) { const a = document.createElement("a"); a.textContent = "Open"; a.href = "#"; a.onclick = e => { e.preventDefault(); api.send("open", task.url); }; row.append(a); }
      panel.append(row);
    }
    $("phases").append(panel);
  }
}

// ---------- Move progress ----------
const missed = () => store.get("missedQuestions", []);
function progress() {
  const focus = {};
  for (let i = 0; i < localStorage.length; i++) {
    const k = localStorage.key(i);
    if (k.startsWith("focus-")) focus[k.slice(6)] = Math.round(store.get(k, 0));
  }
  return { app: "CyberPath", doneTasks: [...done()].sort(), focus, bestQuizScore: store.get("bestQuizScore", 0), missedQuestions: missed() };
}
$("moveProgress").onclick = () => {
  $("moveText").value = JSON.stringify(progress()); $("moveMsg").textContent = ""; $("moveDialog").showModal();
};
$("moveCopy").onclick = () => { $("moveText").select(); document.execCommand("copy"); $("moveMsg").textContent = "Copied."; };
$("moveImport").onclick = () => {
  if (stopLocked()) { $("moveMsg").textContent = "Finish today's locked session first."; return; } // pasted focus time would open the lock
  const p = mergeProgress(progress(), $("moveText").value, { tasks: PHASES.flatMap(x => x.tasks).map(x => x.id), questions: QUIZ.map(x => x.question) });
  if (!p) { $("moveMsg").textContent = "This is not CyberPath progress. Paste the whole text."; return; }
  store.set("doneTasks", p.doneTasks); store.set("bestQuizScore", p.bestQuizScore); store.set("missedQuestions", p.missedQuestions);
  for (const [day, s] of Object.entries(p.focus)) store.set("focus-" + day, Math.max(s, store.get("focus-" + day, 0)));
  T.today = secondsOn(new Date());
  $("moveMsg").textContent = "Added. Nothing you already had was removed.";
  renderTasks(); newQuiz(); render();
};
$("moveDone").onclick = () => $("moveDialog").close();

// ---------- Exercises ----------
let order, index, score, picked, practice;
// practiceMissed: only the questions answered wrong before. They don't change the best score.
function newQuiz(practiceMissed = false) {
  practice = practiceMissed;
  const pool = practice ? QUIZ.filter(q => missed().includes(q.question)) : QUIZ;
  order = pool.map(q => [Math.random(), q]).sort((a, b) => a[0] - b[0]).slice(0, QUIZ_ROUND).map(x => x[1]);
  index = 0; score = 0; picked = null; renderQuiz();
}
function practiceButton() {
  const b = document.createElement("button"); b.textContent = `Practice missed questions (${missed().length})`;
  b.hidden = !missed().length; b.onclick = () => newQuiz(true);
  return b;
}
function renderQuiz() {
  const box = $("quizBox"), best = store.get("bestQuizScore", 0);
  box.innerHTML = "";
  if (index >= order.length) {
    box.innerHTML = `<h2>Done: ${score} of ${order.length} correct</h2><p class="muted">Best score: ${best}</p>`;
    const again = document.createElement("button"); again.className = "primary"; again.textContent = "Try again"; again.onclick = () => newQuiz();
    const row = document.createElement("div"); row.className = "row"; row.append(again, practiceButton()); box.append(row);
    return;
  }
  const q = order[index];
  const head = document.createElement("div"); head.className = "muted mono";
  head.textContent = `Question ${index + 1} of ${order.length} · Score ${score} · Best ${best}`;
  const bar = document.createElement("div"); bar.className = "bar"; bar.innerHTML = `<i style="width:${index / order.length * 100}%"></i>`;
  const text = document.createElement("div"); text.className = "question"; text.textContent = q.question;
  box.append(head, bar, text);
  q.options.forEach((o, i) => {
    const b = document.createElement("button"); b.className = "answer";
    b.innerHTML = "<span></span><span></span>"; b.firstChild.textContent = o;
    if (picked !== null) {
      b.disabled = true;
      if (i === q.answer) { b.classList.add("right"); b.lastChild.textContent = "\u2713"; }
      else if (i === picked) { b.classList.add("wrong"); b.lastChild.textContent = "\u2717"; }
    }
    b.onclick = () => {
      picked = i;
      if (i === q.answer) score++;
      const m = missed().filter(x => x !== q.question);
      store.set("missedQuestions", i === q.answer ? m : [...m, q.question]);
      if (!practice && score > best) store.set("bestQuizScore", score);
      renderQuiz();
    };
    box.append(b);
  });
  if (picked !== null) {
    const why = document.createElement("p"); why.className = "muted"; why.textContent = q.why;
    const next = document.createElement("button"); next.className = "primary"; next.textContent = "Next";
    next.onclick = () => { index++; picked = null; renderQuiz(); };
    const row = document.createElement("div"); row.className = "row"; row.append(next);
    box.append(why, row);
  } else if (index === 0 && !practice) {
    const row = document.createElement("div"); row.className = "row"; row.append(practiceButton()); box.append(row);
  }
}

// ---------- Reminders ----------
// Windows can't schedule notifications for a closed app, so CyberPath checks every 30 s while it runs in the tray.
function renderReminders() {
  $("remindTime").value = store.get("remindTime", "19:00");
  $("dates").innerHTML = "";
  showReminderState();
  for (const r of REMINDERS) {
    const row = document.createElement("div"); row.className = "date" + (r.date < new Date() ? " past" : "");
    const d = document.createElement("span"); d.className = "mono"; d.textContent = r.date.toLocaleDateString([], { day: "numeric", month: "short", year: "numeric" });
    const t = document.createElement("span"); t.textContent = r.text;
    row.append(d, t); $("dates").append(row);
  }
}
function showReminderState() {
  const on = store.get("remindOn", false), future = REMINDERS.filter(r => r.date > new Date()).length;
  $("remindOff").hidden = !on;
  $("remindMsg").textContent = on ? `Reminders on: daily at ${store.get("remindTime", "19:00")} plus ${future} roadmap dates.` : "Reminders are off.";
}
$("remindOn").onclick = () => {
  const time = $("remindTime").value || "19:00", now = new Date();
  // Today's time has already passed: start tomorrow instead of firing right now.
  if (now.toTimeString().slice(0, 5) >= time) store.set("lastDaily", dayKey(now));
  store.set("remindTime", time); store.set("remindOn", true);
  api.send("login-item", true);
  showReminderState();
};
$("remindOff").onclick = () => { store.set("remindOn", false); api.send("login-item", false); showReminderState(); };
function checkReminders() {
  if (!store.get("remindOn", false)) return;
  const now = new Date(), today = dayKey(now);
  const [h, m] = store.get("remindTime", "19:00").split(":").map(Number);
  if (store.get("lastDaily", "") !== today && now.getHours() * 60 + now.getMinutes() >= h * 60 + m) {
    store.set("lastDaily", today);
    new Notification("Study time", { body: "2 hours today (3 on Saturday). Open CyberPath and start a focus session." });
  }
  const fired = new Set(store.get("firedReminders", []));
  for (const r of REMINDERS) {
    // Only dates from the last day: a PC that was off for a month does not get a pile of old reminders.
    if (!fired.has(r.id) && r.date <= now && now - r.date < 86400000) {
      fired.add(r.id);
      new Notification("CyberPath roadmap", { body: r.text });
    }
  }
  store.set("firedReminders", [...fired]);
}

// ---------- Links ----------
function renderLinks() {
  for (const g of LINKS) {
    const panel = document.createElement("div"); panel.className = "panel";
    const h = document.createElement("h2"); h.textContent = g.title; panel.append(h);
    for (const x of g.links) {
      const row = document.createElement("div"); row.className = "link";
      const a = document.createElement("a"); a.href = "#"; a.textContent = x.name;
      a.onclick = e => { e.preventDefault(); api.send("open", x.url); };
      const u = document.createElement("div"); u.textContent = x.url;
      row.append(a, u); panel.append(row);
    }
    $("linkGroups").append(panel);
  }
}

renderTasks(); newQuiz(); renderReminders(); renderLinks(); render();
setInterval(checkReminders, 30000); checkReminders();
setInterval(() => { if (T.status === "Off") { T.today = secondsOn(new Date()); render(); } }, 60000); // new day rolls over
if (await api.lockedToday()) start(); // reopened after being killed during a locked session
