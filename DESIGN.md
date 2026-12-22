# CyberPath design: Datamatics Field

Pure black and white, after Ryoji Ikeda's data installations, held still: no strobing or inversion, because sessions last hours in a dim room. Native macOS controls and SF type on the Mac, Segoe UI and Cascadia Mono on Windows; the world adds palette, density, monospaced figures and one signature move.

## Palette (Theme in Sources/Views.swift, :root in windows/src/style.css)
- Ground and panels #000000, hairlines white at 32%, muted text #9E9E9E, accent white
- State colours, only where they carry meaning: OK #4CC38A (Focused, INFO, goal met), warn #E9B44C (Distracted, MED), critical #EF6B5E (Away, HIGH)

## Signature move
The week barcode (WeekChart): one row per day, one bar per 15 minutes of focus, the 8th bar marks the 2 h goal, rows turn green when the goal is met.

## Shapes and type
- Square corners everywhere; panels are white hairline boxes on black.
- Figures, tags and times in SF Mono; everything else in SF Pro.
- Primary button: white block with a black label (PrimaryButton).
- SeverityTag: dot plus uppercase mono word; status is never colour alone.

## Layout
- Focus: left column (session tag and start time, status word, today and week meters, study lock); right 360 pt column (camera, week barcode, event log).
- Tasks: summary row with a "Now" tag; ticked tasks dim, never disappear.
- Exercises: counter with a progress bar; answers in hairline boxes that turn green or red.
- App icon: white checkmark shield on black.

## Rules
- Keep the five tabs, the menu bar status and the wording.
- No green-on-black terminal text, skulls or code rain; no flashing.

## Alerts
- Distracted or Away: the status panel border turns the state colour (2 pt) and the banner inverts to a solid state-colour block with black bold text. Held, never flashing.
- Sound: Klaxon, a synthesized 740/523 Hz two-tone with odd harmonics, 1.8 s, peak 0.5 so it never clips. "Test alarm" plays it. A reached goal uses the gentle Glass chime instead.
- Focus content caps at 1200 pt wide and centres in full-screen windows.

## Readability and binary field
- Base text is 15 pt (title3) in every tab; captions 13 pt; figures 34 pt mono; status word 56 pt.
- BinaryField: a still, deterministic field of 0s and 1s in white at 9% behind the Focus panels only. Panels are opaque, so no text sits on it. Never animated.
