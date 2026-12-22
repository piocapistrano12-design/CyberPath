// Pure logic, free of Electron and the camera, so `npm test` can check it. Port of the Mac app's
// FocusState, StudyRules and Klaxon.

const DAILY_GOAL = 2 * 3600; // seconds of focus per day

class FocusState {
  constructor() {
    this.awayAfter = 10;       // no face this long = Away
    this.distractedAfter = 8;  // looking away this long = Distracted
    this.maxYaw = 0.45;        // about 26 degrees left/right of calibrated pose
    this.maxPitch = 0.35;      // about 20 degrees up/down (phone in lap)
    this.realertEvery = 60;
    this.baselineYaw = 0; this.baselinePitch = 0;
    this.status = "Focused";
    this.focusedSeconds = 0;
    this.pending = 0;          // unconfirmed focus time while the user is not looking
    this.turned = false;       // a turned face was seen since the last look at the screen
    this.noFaceSince = null; this.lookAwaySince = null; this.lastAlert = null; this.lastTick = null;
  }

  // Forgets what happened before a break, so its end does not count as time away.
  restart(now) {
    this.status = "Focused"; this.pending = 0; this.turned = false; this.lastTick = now;
    this.noFaceSince = null; this.lookAwaySince = null; this.lastAlert = null;
  }

  // sample: null for no face, or {yaw, pitch} in radians. now: seconds. Returns an alert message or null.
  update(sample, now) {
    // Gaps over 2 s (PC asleep, camera stall) are not counted as focus time.
    if (this.lastTick !== null && this.status === "Focused") this.pending += Math.min(now - this.lastTick, 2);
    this.lastTick = now;
    const looking = !!sample && Math.abs(sample.yaw - this.baselineYaw) <= this.maxYaw && Math.abs(sample.pitch - this.baselinePitch) <= this.maxPitch;
    if (looking) { this.noFaceSince = null; this.lookAwaySince = null; this.turned = false; }
    else {
      if (sample && this.status === "Away") this.lookAwaySince = null; // just came back: allow the full 8 s to settle
      // A bowed head often flickers between "turned" and "no face", so both keep the look-away clock running.
      if (this.lookAwaySince === null) this.lookAwaySince = now;
      if (sample) { this.noFaceSince = null; this.turned = true; }
      else if (this.noFaceSince === null) this.noFaceSince = now;
    }
    let next = "Focused";
    if (this.noFaceSince !== null && now - this.noFaceSince >= this.awayAfter) next = "Away";
    else if (this.turned && this.lookAwaySince !== null && now - this.lookAwaySince >= this.distractedAfter) next = "Distracted";
    // A short glance away counts once the user looks back. Time that ends in Away or Distracted never counts.
    if (looking) { this.focusedSeconds += this.pending; this.pending = 0; } else if (next !== "Focused") this.pending = 0;
    const prev = this.status;
    this.status = next;
    if (next === "Focused") { this.lastAlert = null; return null; }
    const due = next !== prev || this.lastAlert === null || now - this.lastAlert >= this.realertEvery;
    if (!due) return null;
    this.lastAlert = now;
    return next === "Away" ? "You left the camera. Come back and keep studying." : "You look distracted. Eyes back on the lesson.";
  }
}

// Notices when the camera stops delivering frames (unplugged, taken by another app, frozen).
class CameraWatch {
  constructor(now) { this.lastFrame = now; this.lastCheck = now; }
  frame(now) { this.lastFrame = now; }
  // Seconds without a new frame. Time the computer slept is left out.
  silent(now) {
    const gap = now - this.lastCheck;
    if (gap > 5) this.lastFrame = Math.min(now, this.lastFrame + gap);
    this.lastCheck = now;
    return now - this.lastFrame;
  }
}
const CAMERA_LOST_AFTER = 5;    // seconds without a frame before the session says the camera failed
const CAMERA_UNLOCK_AFTER = 60; // then Stop unlocks, because 2 h can't be reached without a camera

// Breaks: each 25 minutes of focus in a session earns one 5-minute break. The study lock stays on.
const BREAK_EVERY = 25 * 60, BREAK_LENGTH = 5 * 60;
const breaksLeft = (focused, used) => Math.floor(focused / BREAK_EVERY) - used;

// Days in a row that reached the daily goal. Today only adds to it, so the streak is not lost before the day is over.
function streak(secondsBack) { // secondsBack(n): focus n days ago
  let n = secondsBack(0) >= DAILY_GOAL ? 1 : 0;
  for (let back = 1; secondsBack(back) >= DAILY_GOAL; back++) n++;
  return n;
}

// Joins progress from another device into this one's. Nothing is lost: ticked tasks add up, the higher number wins.
// Returns null when the text is not a CyberPath export.
function mergeProgress(mine, text, known) {
  let p; try { p = JSON.parse(text); } catch { return null; }
  if (!p || p.app !== "CyberPath" || !Array.isArray(p.doneTasks) || typeof p.focus !== "object" || !p.focus) return null;
  const join = (a, b, valid) => [...new Set([...a, ...(Array.isArray(b) ? b : []).filter(x => valid.includes(x))])];
  const focus = { ...mine.focus };
  for (const [day, s] of Object.entries(p.focus))
    if (/^\d{4}-\d\d-\d\d$/.test(day) && Number.isFinite(s) && s >= 0 && s <= 86400) focus[day] = Math.max(focus[day] || 0, s);
  const best = Number.isInteger(p.bestQuizScore) && p.bestQuizScore <= QUIZ_ROUND ? p.bestQuizScore : 0;
  return { app: "CyberPath", doneTasks: join(mine.doneTasks, p.doneTasks, known.tasks), focus,
    bestQuizScore: Math.max(mine.bestQuizScore, best), missedQuestions: join(mine.missedQuestions, p.missedQuestions, known.questions) };
}
const QUIZ_ROUND = 20; // questions in one round

// Emergency exit: typing the sentence starts a wait, then the session ends. Slow enough that it is never the easy way out.
const EXIT_SENTENCE = "I am ending my study session early";
const EXIT_WAIT = 120; // seconds
const exitConfirmed = typed => typed.trim().toLowerCase().replace(/\s+/g, " ").replace(/\.$/, "") === EXIT_SENTENCE.toLowerCase();

// The lock belongs to the day it started, so it ends at midnight even though a new day's total starts at 0.
function lockHolds({ running, lockOn, lockDay, day, seconds, cameraSilent }) {
  return running && lockOn && lockDay === day && seconds < DAILY_GOAL && cameraSilent < CAMERA_UNLOCK_AFTER;
}

// Study lock rules. Windows apps are matched by process name ("chrome" for chrome.exe).
const Rules = {
  // Windows itself stays usable: taskbar, Start, search, settings, sign-in and UAC prompts.
  // lock.ps1 reports the Store app inside an ApplicationFrameHost window; the host's own name only appears when it can't tell.
  system: new Set(["cyberpath", "electron", "explorer", "searchhost", "searchapp", "startmenuexperiencehost",
    "shellexperiencehost", "lockapp", "textinputhost", "applicationframehost", "systemsettings", "taskmgr",
    "consent", "credentialuibroker", "logonui", "snippingtool", "screenclippinghost"]),
  defaultApps: "chrome, msedge, firefox, brave, windowsterminal, cmd, powershell, pwsh, virtualbox, virtualboxvm, wireshark, notepad",
  browsers: new Set(["chrome", "msedge", "brave", "firefox", "opera", "vivaldi"]),

  get defaultSites() {
    const { LINKS, PHASES } = typeof module !== "undefined" ? require("./data.js") : window.CyberData;
    const urls = LINKS.flatMap(g => g.links.map(x => x.url)).concat(PHASES.flatMap(p => p.tasks).filter(x => x.url).map(x => x.url));
    return [...new Set(urls.map(Rules.clean).concat(["google.com", "qualys.com"]))].sort().join(", ");
  },

  // "https://www.YouTube.com/x" -> "youtube.com", so pasted links work as site names.
  clean(s) {
    s = s.toLowerCase().trim();
    const i = s.indexOf("://"); if (i >= 0) s = s.slice(i + 3);
    const slash = s.indexOf("/"); if (slash >= 0) s = s.slice(0, slash);
    s = s.replace(/:\d+$/, "");
    return s.startsWith("www.") ? s.slice(4) : s;
  },

  list(raw) { return new Set(raw.split(/[,\s]+/).map(Rules.clean).map(s => s.replace(/\.exe$/, "")).filter(Boolean)); },

  blocks(proc, allowed) {
    proc = proc.toLowerCase().replace(/\.exe$/, "");
    if (!proc) return false; // Windows did not say which app it is
    return !(Rules.system.has(proc) || allowed.has(proc));
  },

  // url: the browser address bar text, which often has no "https://".
  allows(url, sites) {
    url = (url || "").trim();
    if (!url.includes("://")) {
      if (/\s/.test(url) || !url.includes(".")) return true; // typed search text, new tab, empty
      url = "https://" + url;
    }
    let u;
    try { u = new URL(url); } catch { return true; }
    if (u.protocol !== "http:" && u.protocol !== "https:") return true; // browser settings and local files stay open
    const host = Rules.clean(u.hostname);
    if (host === "localhost" || /^[\d.]+$/.test(host)) return true; // lab machines by IP
    for (const s of sites) if (host === s || host.endsWith("." + s)) return true;
    return false;
  },
};

// Harsh two-tone klaxon, synthesized so it needs no sound file: 740/523 Hz with odd harmonics, 1.8 s.
function klaxonSamples(rate = 44100) {
  const seconds = 1.8, step = 0.3, out = new Float32Array(Math.floor(rate * seconds));
  let phase = 0;
  for (let i = 0; i < out.length; i++) {
    const t = i / rate;
    phase += 2 * Math.PI * (Math.floor(t / step) % 2 === 0 ? 740 : 523) / rate;
    const wave = Math.sin(phase) + 0.5 * Math.sin(3 * phase) + 0.3 * Math.sin(5 * phase); // odd harmonics = buzzy
    const fade = Math.min(1, (t % step) / 0.01) * Math.min(1, (seconds - t) / 0.05); // no clicks
    out[i] = Math.max(-1, Math.min(1, wave)) * 0.5 * fade;
  }
  return out;
}

// Head pose from MediaPipe's 4x4 facial transformation matrix (column-major): direction of the face's forward axis.
function poseFromMatrix(m) {
  const x = m[8], y = m[9], z = m[10];
  return { yaw: Math.atan2(x, z), pitch: Math.atan2(-y, Math.hypot(x, z)) };
}

function hoursMinutes(seconds) {
  const m = Math.max(0, Math.floor(seconds / 60));
  return `${Math.floor(m / 60)} h ${m % 60} m`;
}

const Logic = { DAILY_GOAL, CAMERA_LOST_AFTER, FocusState, CameraWatch, lockHolds, BREAK_EVERY, BREAK_LENGTH, breaksLeft, streak, mergeProgress, QUIZ_ROUND, EXIT_SENTENCE, EXIT_WAIT, exitConfirmed, Rules, klaxonSamples, poseFromMatrix, hoursMinutes };
if (typeof module !== "undefined") module.exports = Logic; else window.Logic = Logic;
