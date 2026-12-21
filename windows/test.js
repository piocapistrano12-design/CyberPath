// Self-checks for the pure logic. Run: npm test
const assert = require("assert");
const { FocusState, Rules, klaxonSamples, poseFromMatrix, hoursMinutes } = require("./src/logic.js");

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
console.log("FocusState self-test passed");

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
