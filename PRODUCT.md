# Product

<!-- impeccable:product-schema 1 -->

## Platform

macOS (native SwiftUI) and Windows (Electron). There is no iOS or Android version.

## Users

One self-taught learner in the Philippines working toward an entry-level cybersecurity job (SOC or GRC analyst) without a degree. Studies in the evening in a dim room, about 15 hours a week, mostly watching course videos in a browser and switching to CyberPath with Cmd-Tab or glancing at its menu bar status.

## Product Purpose

CyberPath keeps a 12-month study roadmap on track. During a focus session it uses the computer's camera to show whether the learner is focused, distracted or away, and alerts when they leave or look away. A study lock keeps the session going until 2 hours of focus are done that day, and blocks other apps and sites. It also holds the roadmap checklist, a practice quiz (rounds of 20 from 40 questions), study reminders and the course links. Success is steady weekly study time toward the 15-hour goal and roadmap tasks ticked off.

## Positioning

A personal study companion tied to one specific roadmap (Google Cybersecurity Certificate, TryHackMe SOC Level 1, GRC Mastery, CompTIA Security+ SY0-801), with on-device camera presence checks. It is not a general to-do list or Pomodoro timer.

## Operating Context

- Used beside video lessons (Coursera, TryHackMe, Professor Messer) that play in another app.
- Study sessions of 2 to 3 hours, evenings, low ambient light.
- Camera frames are checked on the computer only, never saved or sent.

## Capabilities and Constraints

- Mac: native SwiftUI app, compiled with `swiftc` from the Command Line Tools (no Xcode). Apple Silicon, macOS 14 or later. Follow Apple platform conventions.
- Windows: Electron app for Windows 10 and 11, with a PowerShell helper for the study lock and MediaPipe for head pose. Same tabs, wording and rules as the Mac app.
- The roadmap, links, quiz and dates exist twice: `Sources/Data.swift` and `Sources/App.swift` for the Mac, `windows/src/data.js` for Windows. `npm test` in `windows/` fails when they differ. The focus and lock rules also exist twice (`Sources/FocusTracker.swift`, `Sources/StudyLock.swift` and `windows/src/logic.js`), each with its own self-test: change both.
- Focus time counts only while the user looks at the screen. A glance away counts if they look back before the alarm; time that ends in Distracted or Away does not.
- Every 25 minutes of focus in a session earns one 5-minute break: alarms off, no time counted, lock still on.
- Progress moves between devices as pasted text, never through a server. Pasting is refused during a locked session, because added focus time would open the lock.
- The lock ends at 2 hours of focus, at midnight, when the camera has been dead for 1 minute, or through Emergency exit (type a sentence, wait 2 minutes). It never blocks shutdown or sign-out.
- Must stay: the five tabs (Focus, Tasks, Exercises, Reminders, Links), the menu bar (Mac) or tray (Windows) status, and all wording word for word (tasks, quiz, labels, messages).
- Data lives on the computer (UserDefaults on the Mac, localStorage on Windows): ticked tasks, focus seconds per day, best quiz score, missed questions, reminder time, camera calibration.

## Brand Commitments

- Name: CyberPath.
- The user asked for a cybersecurity theme, and does not want hacker-movie cliché (green Matrix text, skulls, code rain).

## Evidence on Hand

Real content only: roadmap tasks, quiz questions, roadmap dates and course links in `Sources/Data.swift` and `Sources/App.swift`, copied in `windows/src/data.js`. No logo or brand assets exist.

## Product Principles

1. The lesson video comes first; CyberPath is glanced at, not stared at.
2. Focus status reads in under a second, in the window and in the menu bar.
3. The camera's state is always visible; privacy is stated plainly.
4. Calm enough for 2 to 3 hour evening sessions.

## Accessibility & Inclusion

Long sessions in low light: comfortable contrast without glare, no flashing, and status never shown by colour alone (icon plus word).
