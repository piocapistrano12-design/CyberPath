# CyberPath

A study companion for becoming a cybersecurity analyst without a degree. It follows the UnixGuy-style roadmap: free badges, the Google Cybersecurity Certificate, GRC Mastery, TryHackMe SOC Level 1 and CompTIA Security+. It also uses your camera to keep you honest while you study.

There are two versions with the same features:

- **Windows**: an installer `.exe`, built from [`windows/`](windows/).
- **macOS**: a native SwiftUI app, built from [`Sources/`](Sources/).

## Screenshots

**Focus**: camera status, 2-hour daily goal, 7-day chart and study lock.

![Focus tab](docs/screenshots/focus.png)

**Tasks**: the roadmap from easiest to hardest, with progress per phase.

![Tasks tab](docs/screenshots/tasks.png)

**Exercises**: the 20-question practice quiz.

![Exercises tab](docs/screenshots/quiz.png)

**Reminders**: a daily study reminder and the roadmap dates.

![Reminders tab](docs/screenshots/reminders.png)

**Links**: every course link in one place.

![Links tab](docs/screenshots/links.png)

## What's inside the app

| Tab | What it does |
|---|---|
| **Focus** | Starts a focus session. The camera checks your head pose four times a second and shows **Focused**, **Distracted** (head turned away or looking down at a phone for 8 s) or **Away** (no face for 10 s). Distracted and Away sound a klaxon alarm and show a notification. Includes a **Calibrate** button, a 2-hour daily goal, a 7-day bar chart, a 15-hour weekly goal and an event log. |
| **Tasks** | The roadmap from easiest to hardest, as 34 tick-box tasks in 7 phases (Set up, Foundations, Google certificate, GRC Mastery, TryHackMe SOC Level 1, Security+, Job hunt), each with links to the courses. |
| **Exercises** | A 20-question practice quiz: CIA triad, ports, phishing, Linux, SIEM, MFA, encryption, risk, NIST CSF, ISO 27001, SOC work, incident response, Windows event IDs. Keeps your best score. |
| **Reminders** | A daily study reminder at a time you choose, plus reminders for each roadmap date. |
| **Links** | All course links: Google, TryHackMe, GRC Mastery, Security+, Professor Messer, Cisco, IBM, Fortinet, Centri, AttackIQ, OPSWAT, Qualys and UnixGuy. |

### Study lock

The study lock is on by default. During a session it:

- **Blocks other apps.** Any app not on your allowed list is minimized as soon as it comes to the front. File Explorer, Settings, Task Manager and the taskbar always work.
- **Blocks other sites.** A browser tab on a site not on your study list is closed. This works in Chrome, Edge, Brave and Firefox. Course sites, Google and lab IP addresses are allowed by default.
- **Cannot be stopped early.** Stop session, Quit and closing the window are disabled until you reach 2 hours of focus that day. If CyberPath is killed from Task Manager, it reopens itself and continues the session. The lock ends at midnight. It never blocks Windows from shutting down or signing out.

To change the lists, use **Allowed apps and sites…** on the Focus tab before you start a session. You can also turn the study lock off there.

### Privacy

The camera runs only during a session. Frames are checked on your own computer and are never saved or sent anywhere. All data (ticked tasks, focus time, quiz score, settings) stays on your computer.

## Install on Windows

You need Windows 10 or 11 (64-bit) and a webcam.

1. Open the [**Releases**](../../releases/latest) page and download **`CyberPath-Setup-1.0.0.exe`**.
2. Run it. The app is not code-signed, so Windows SmartScreen may say *"Windows protected your PC"*. Click **More info**, then **Run anyway**.
3. Choose an install folder and click **Install**. A desktop shortcut and a Start menu entry are created.
4. Open **CyberPath** and click **Start focus session**.
5. If the camera does not start, open **Settings > Privacy & security > Camera** and turn on **Camera access** and **Let desktop apps access your camera**.
6. Sit the way you study, look at the screen, and click **Calibrate** once.

Closing the window keeps CyberPath running in the system tray, next to the clock. Right-click the tray icon to see your status, start or stop a session, or quit. To uninstall, use **Settings > Apps > Installed apps > CyberPath > Uninstall**.

**Reminders on Windows:** Windows can only show CyberPath reminders while the app is running. When you click **Turn on reminders**, CyberPath is set to start in the tray when Windows starts.

## Build it yourself

### Windows (from source)

Requires [Node.js](https://nodejs.org/) 20 or later.

```bash
cd windows
npm ci
npm test
npm run dist
```

The installer is written to `windows/dist/CyberPath-Setup-1.0.0.exe`. To run without installing, use `npm start`.

GitHub Actions builds the installer automatically on a Windows machine whenever a version tag such as `v1.0.0` is pushed ([`.github/workflows/windows.yml`](.github/workflows/windows.yml)), and attaches it to the release.

### macOS

Requires an Apple Silicon Mac with macOS 14 or later and the Xcode Command Line Tools.

```bash
./build.sh
```

This builds `build/CyberPath.app`. Copy it to `/Applications`.

## Repository layout

```
CyberPath/
├── README.md                  this file
├── docs/screenshots/          the screenshots in this README
├── .github/workflows/
│   └── windows.yml            builds the Windows .exe and attaches it to the release
├── windows/                   Windows app (Electron)
│   ├── package.json           app info, dependencies and installer settings
│   ├── package-lock.json      exact dependency versions
│   ├── test.js                self-tests: focus logic, study lock rules, alarm, head pose
│   ├── build/icon.png         app icon used by the installer
│   ├── models/
│   │   └── face_landmarker.task   MediaPipe face model (Apache 2.0, from Google)
│   └── src/
│       ├── main.js            window, tray, close lock, relaunch guard, study lock
│       ├── preload.js         the safe bridge between the page and the app
│       ├── lock.ps1           PowerShell helper: reads the front app and browser address, minimizes or closes tabs
│       ├── index.html         the five tabs
│       ├── style.css          the look: black, white hairlines, mono figures
│       ├── renderer.js        camera tracking, alerts and all tab logic
│       ├── logic.js           focus state machine, study lock rules, alarm sound, head pose math
│       ├── data.js            roadmap tasks, links, quiz questions and reminder dates
│       ├── binary.svg         the faint binary background on the Focus tab
│       └── icon.png           tray and window icon
├── Sources/                   macOS app (SwiftUI)
│   ├── App.swift              app entry, quit lock, reminders
│   ├── Data.swift             roadmap tasks, links and quiz questions
│   ├── FocusTracker.swift     camera, head pose, focus state, klaxon, relaunch guard
│   ├── StudyLock.swift        hides other apps and closes off-list browser tabs
│   └── Views.swift            the five tabs and the menu bar status
├── build.sh                   builds the macOS app
├── Info.plist                 macOS app info and permission texts
├── AppIcon.icns               macOS app icon
├── DESIGN.md                  design notes (Datamatics Field look)
└── PRODUCT.md                 product notes
```

## Credits

- Face tracking: [MediaPipe Face Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker) (Apache 2.0) on Windows, Apple Vision on macOS.
- Roadmap approach inspired by [UnixGuy](https://www.youtube.com/@UnixGuy). CyberPath is not affiliated with UnixGuy, Google, TryHackMe, CompTIA or any course provider.

## License

MIT
