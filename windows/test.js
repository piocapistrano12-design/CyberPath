// Self-checks for the pure logic. Run: npm test
const assert = require("assert");
const { FocusState, CameraWatch, lockHolds, breaksLeft, streak, mergeProgress, exitConfirmed, Rules, klaxonSamples, poseFromMatrix, hoursMinutes } = require("./src/logic.js");

// Focus state machine: same cases as the Mac app's FocusState.selfTest.
const s = new FocusState(); const alerts = [];
const run = (sample, from, to) => { for (let i = from; i < to; i++) { const a = s.update(sample, i); if (a) alerts.push(a); } };
run({ yaw: 0, pitch: 0 }, 0, 30);
assert(s.status === "Focused" && alerts.length === 0, "looking at screen should be Focused");
assert(Math.abs(s.focusedSeconds - 29) < 0.01, "29 s focused");
run(null, 30, 45);
assert(s.status === "Away" && alerts.length === 1, "Away after 10 s, one alert");
run(null, 45, 101);
assert(alerts.length === 2, "re-alert 60 s after first Away alert");
run({ yaw: 0, pitch: 0 }, 101, 105);
assert(s.status === "Focused", "back to Focused");
run({ yaw: 0, pitch: 0.8 }, 105, 114);
assert(s.status === "Distracted" && alerts.length === 3, "Distracted after 8 s, one alert");
run({ yaw: 0, pitch: 0.8 }, 114, 120);
assert(alerts.length === 3, "no repeat alert inside 60 s");
const c = new FocusState(); c.baselineYaw = 0.5;
c.update({ yaw: 0.6, pitch: 0 }, 0); c.update({ yaw: 0.6, pitch: 0 }, 20);
assert(c.status === "Focused", "calibrated pose counts as Focused");

// Time away never counts, a short glance does, and a flickering bowed head is still a look away.
const straight = { yaw: 0, pitch: 0 }, down = { yaw: 0, pitch: 0.8 };
const feed = samples => { const f = new FocusState(); samples.forEach((x, i) => f.update(x, i)); return f; };
const fill = (n, x) => Array(n).fill(x);
assert.strictEqual(feed([...fill(11, straight), ...fill(30, null), straight]).focusedSeconds, 10, "an absence adds nothing");
assert.strictEqual(feed([...fill(11, straight), ...fill(30, down), straight]).focusedSeconds, 10, "looking at a phone adds nothing");
assert.strictEqual(feed([...fill(11, straight), ...fill(4, down), straight]).focusedSeconds, 15, "a 4 s glance counts");
const flicker = feed([straight, ...Array.from({ length: 12 }, (_, i) => i % 2 ? null : down)]);
assert.strictEqual(flicker.status, "Distracted", "face flickering in and out while looking down");
assert.strictEqual(feed([straight, ...fill(20, null), ...fill(5, down)]).status, "Focused", "8 s to settle after coming back");
console.log("FocusState self-test passed");

// Breaks, streak and moving progress.
assert(breaksLeft(1499, 0) === 0 && breaksLeft(1500, 0) === 1 && breaksLeft(3100, 1) === 1 && breaksLeft(1500, 1) === 0);
const rested = feed([...fill(11, straight), ...fill(3, null)]);
rested.restart(400); rested.update(null, 401);
assert(rested.status === "Focused" && rested.focusedSeconds === 10, "a break is not time away and adds nothing");
const days = list => n => list[n] || 0;
assert(streak(days([7200, 7200, 100, 7200])) === 2 && streak(days([10, 7200, 7200])) === 2 && streak(days([])) === 0);
const mine = { app: "CyberPath", doneTasks: ["a"], focus: { "2026-12-20": 100, "2026-12-21": 50 }, bestQuizScore: 9, missedQuestions: ["q1"] };
const known = { tasks: ["a", "b"], questions: ["q1", "q2"] };
const other = { app: "CyberPath", doneTasks: ["b", "nonsense"], focus: { "2026-12-20": 40, "2026-12-21": 70, "2026-12-22": 1e9, x: 5 }, bestQuizScore: 12, missedQuestions: ["q2"] };
assert.deepStrictEqual(mergeProgress(mine, JSON.stringify(other), known),
  { app: "CyberPath", doneTasks: ["a", "b"], focus: { "2026-12-20": 100, "2026-12-21": 70 }, bestQuizScore: 12, missedQuestions: ["q1", "q2"] });
assert(["", "hello", "{}", "null", '{"app":"Other"}', '{"app":"CyberPath","doneTasks":[],"focus":null}'].every(t => mergeProgress(mine, t, known) === null));
console.log("Breaks, streak and progress self-test passed");

// Camera failure and the lock's end.
const w = new CameraWatch(0);
for (let i = 1; i <= 70; i++) w.silent(i);
assert(w.silent(70) === 70, "70 s without a frame");
w.frame(70); assert(w.silent(71) === 1, "camera back");
assert(w.silent(4000) === 1, "sleep is not a camera failure");
const lock = { running: true, lockOn: true, lockDay: "a", day: "a", seconds: 10, cameraSilent: 0 };
assert(lockHolds(lock));
assert(!lockHolds({ ...lock, day: "b", seconds: 0 }), "ends at midnight");
assert(!lockHolds({ ...lock, seconds: 7200 }), "ends at 2 h");
assert(lockHolds({ ...lock, cameraSilent: 59 }) && !lockHolds({ ...lock, cameraSilent: 60 }), "a dead camera unlocks Stop after 60 s");
assert(!lockHolds({ ...lock, running: false }) && !lockHolds({ ...lock, lockOn: false }));
assert(exitConfirmed(" i am ending my  study session early. ") && !exitConfirmed("") && !exitConfirmed("I am ending"));
console.log("Lock self-test passed");

// Study rules.
const sites = Rules.list("coursera.org, tryhackme.com\nhttps://www.youtube.com/watch?v=1");
assert(Rules.allows("https://www.coursera.org/learn/x", sites));
assert(Rules.allows("coursera.org/learn/x", sites), "address bar text without https");
assert(Rules.allows("https://auth.tryhackme.com/login", sites), "subdomains allowed");
assert(Rules.allows("m.youtube.com/watch?v=2", sites), "pasted link works as a site");
assert(!Rules.allows("https://www.reddit.com/", sites), "other sites blocked");
assert(!Rules.allows("reddit.com", sites), "other sites blocked without https");
assert(!Rules.allows("https://notcoursera.org/", sites), "suffix must match a whole name");
assert(Rules.allows("chrome://newtab/", sites) && Rules.allows("", sites) && Rules.allows("how to chmod", sites));
assert(Rules.allows("http://10.10.12.5/", sites) && Rules.allows("localhost:3000", sites), "lab machines allowed");
const apps = Rules.list(Rules.defaultApps);
assert(!Rules.blocks("chrome.exe", apps) && !Rules.blocks("explorer", apps) && !Rules.blocks("CyberPath", apps));
assert(Rules.blocks("Discord", apps) && Rules.blocks("spotify", apps));
assert(!Rules.blocks("", apps), "an unknown app is left alone");
assert(!Rules.blocks("Spotify.exe", Rules.list("spotify.exe")), "user can allow Spotify");
assert(["coursera.org", "tryhackme.com", "youtube.com", "google.com"].every(x => Rules.list(Rules.defaultSites).has(x)));
console.log("Rules self-test passed");

// Klaxon must be loud but never clip.
const peak = klaxonSamples().reduce((m, v) => Math.max(m, Math.abs(v)), 0);
assert(peak > 0.3 && peak <= 0.5, "klaxon peak " + peak);
console.log("Klaxon self-test passed");

// Head pose: identity matrix = looking straight; face turned 30 degrees gives yaw about 0.52 rad.
const id = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1];
assert.deepStrictEqual(poseFromMatrix(id), { yaw: 0, pitch: -0 });
const a = Math.PI / 6, turned = [Math.cos(a),0,-Math.sin(a),0, 0,1,0,0, Math.sin(a),0,Math.cos(a),0, 0,0,0,1];
assert(Math.abs(Math.abs(poseFromMatrix(turned).yaw) - a) < 1e-9);
assert(hoursMinutes(5400) === "1 h 30 m");
console.log("Pose self-test passed");

// The Mac app keeps its own copy of the roadmap, links, quiz and dates in Swift. Both must say the same.
const fs = require("fs"), path = require("path");
const { URLS, PHASES, LINKS, QUIZ, REMINDERS } = require("./src/data.js");
const source = f => fs.readFileSync(path.join(__dirname, "../Sources", f), "utf8");
const swift = source("Data.swift"), str = '"((?:[^"\\\\]|\\\\.)*)"';
const all = (re, text = swift) => [...text.matchAll(new RegExp(re, "g"))].map(m => m.slice(1).map(x => x === undefined ? undefined : x.replace(/\\"/g, '"')));
const swiftUrls = Object.fromEntries(all(`static let (\\w+) = ${str}`));
delete swiftUrls.roadmapDoc; // the user's private document, only in the Mac app
assert.deepStrictEqual(swiftUrls, URLS, "links differ between Mac and Windows");
assert.deepStrictEqual(all(`Phase\\(id: ${str}, title: ${str}, dates: ${str}`), PHASES.map(p => [p.id, p.title, p.dates]));
assert.deepStrictEqual(all(`RoadmapTask\\(id: ${str}, title: ${str}(?:, url: URLs\\.(\\w+))?\\)`).map(([id, title, u]) => [id, title, URLS[u]]),
  PHASES.flatMap(p => p.tasks).map(x => [x.id, x.title, x.url]), "roadmap tasks differ");
assert.deepStrictEqual(all(`LinkItem\\(name: ${str}, url: URLs\\.(\\w+)\\)`).filter(x => x[1] !== "roadmapDoc").map(([n, u]) => [n, URLS[u]]),
  LINKS.flatMap(g => g.links).map(x => [x.name, x.url]), "links differ");
assert.deepStrictEqual(all(`QuizQuestion\\(question: ${str},\\s*options: \\[(.*?)\\], answer: (\\d),\\s*why: ${str}`).map(([q, o, a, y]) => [q, all(str, o).flat(), +a, y]),
  QUIZ.map(q => [q.question, q.options, q.answer, q.why]), "quiz differs");
assert.deepStrictEqual(all(`\\("(\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d)", ${str}\\)`, source("App.swift")).map(([d, x]) => [d.replace(" ", "T"), x]),
  REMINDERS.map(r => [r.id, r.text]), "reminder dates differ");
console.log(`Mac and Windows content match: ${PHASES.flatMap(p => p.tasks).length} tasks, ${QUIZ.length} questions, ${REMINDERS.length} dates`);
