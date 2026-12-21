# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

One self-taught learner in the Philippines working toward an entry-level cybersecurity job (SOC or GRC analyst) without a degree. Studies in the evening in a dim room, about 15 hours a week, mostly watching course videos in a browser and switching to CyberPath with Cmd-Tab or glancing at its menu bar status.

## Product Purpose

CyberPath keeps a 12-month study roadmap on track. During a focus session it uses the Mac's camera to show whether the learner is focused, distracted or away, and alerts when they leave or look away. It also holds the roadmap checklist, a 20-question practice quiz, study reminders and the course links. Success is steady weekly study time toward the 15-hour goal and roadmap tasks ticked off.

## Positioning

A personal study companion tied to one specific roadmap (Google Cybersecurity Certificate, TryHackMe SOC Level 1, GRC Mastery, CompTIA Security+ SY0-801), with on-device camera presence checks. It is not a general to-do list or Pomodoro timer.

## Operating Context

- Used beside video lessons (Coursera, TryHackMe, Professor Messer) that play in another app.
- Study sessions of 2 to 3 hours, evenings, low ambient light.
- Camera frames are checked on the Mac only, never saved or sent.

## Capabilities and Constraints

- Native macOS app in SwiftUI, compiled with `swiftc` from the Command Line Tools (no Xcode). Apple Silicon, macOS 14 or later. Recorded as `ios` above because this field has no macOS value; follow Apple platform conventions for the Mac.
- Must stay: the five tabs (Focus, Tasks, Exercises, Reminders, Links), the menu bar status, and all wording word for word (tasks, quiz, labels, messages).
- Data lives in UserDefaults: ticked tasks, focus seconds per day, best quiz score, reminder time, camera calibration.

## Brand Commitments

- Name: CyberPath.
- The user asked for a cybersecurity theme, and does not want hacker-movie cliché (green Matrix text, skulls, code rain).

## Evidence on Hand

Real content only: roadmap tasks, quiz questions, roadmap dates and course links in `Sources/Data.swift` and `Sources/App.swift`. No logo or brand assets exist.

## Product Principles

1. The lesson video comes first; CyberPath is glanced at, not stared at.
2. Focus status reads in under a second, in the window and in the menu bar.
3. The camera's state is always visible; privacy is stated plainly.
4. Calm enough for 2 to 3 hour evening sessions.

## Accessibility & Inclusion

Long sessions in low light: comfortable contrast without glare, no flashing, and status never shown by colour alone (icon plus word).
