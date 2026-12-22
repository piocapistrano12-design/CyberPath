import AVFoundation
import SwiftUI

func hoursMinutes(_ seconds: TimeInterval) -> String {
    let m = Int(seconds) / 60
    return "\(m / 60) h \(m % 60) m"
}

struct ContentView: View {
    @EnvironmentObject var tracker: FocusTracker

    var body: some View {
        TabView {
            FocusView().tabItem { Label("Focus", systemImage: "eye") }
            RoadmapView().tabItem { Label("Tasks", systemImage: "checklist") }
            QuizView().tabItem { Label("Exercises", systemImage: "questionmark.circle") }
            RemindersView().tabItem { Label("Reminders", systemImage: "bell") }
            LinksView().tabItem { Label("Links", systemImage: "link") }
        }
        .frame(minWidth: 900, minHeight: 700)
        .font(.title3)
        .background(Theme.ground)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .background(CloseLock(locked: tracker.stopLocked))
    }
}

/// Greys out the window's close button (and Cmd-W) while the study lock holds.
struct CloseLock: NSViewRepresentable {
    let locked: Bool
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { view.window?.standardWindowButton(.closeButton)?.isEnabled = !locked }
    }
}

// MARK: Focus

/// Datamatics field: pure black ground, white hairlines and figures; state colours only where they carry meaning.
enum Theme {
    static let ground = Color.black
    static let panel = Color.black
    static let line = Color.white.opacity(0.32)
    static let muted = Color(white: 0.62)
    static let accent = Color.white
    static let ok = Color(red: 0x4C/255, green: 0xC3/255, blue: 0x8A/255)
    static let warn = Color(red: 0xE9/255, green: 0xB4/255, blue: 0x4C/255)
    static let critical = Color(red: 0xEF/255, green: 0x6B/255, blue: 0x5E/255)
    static func figure(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }

    static func color(_ p: Presence) -> Color {
        switch p { case .off: return muted; case .present: return ok; case .onBreak: return accent; case .distracted: return warn; case .away: return critical }
    }
    static func color(_ l: FocusEvent.Level) -> Color {
        switch l { case .info: return ok; case .medium: return warn; case .high: return critical }
    }
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .background(Color.white.opacity(!enabled ? 0.35 : configuration.isPressed ? 0.75 : 1))
    }
}

/// The signature mark: a severity tag, colour plus word, never colour alone.
struct SeverityTag: View {
    let text: String
    let color: Color
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text.uppercased()).font(.system(size: 13, weight: .bold, design: .monospaced))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7).padding(.vertical, 3)
        .background(color.opacity(0.14), in: Rectangle())
    }
}

/// A slate work area with a hairline border.
struct Panel<Content: View>: View {
    var border: Color = Theme.line
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(Theme.panel, in: Rectangle())
            .overlay(Rectangle().strokeBorder(border, lineWidth: border == Theme.line ? 1 : 2))
    }
}

struct Meter: View {
    let title: String
    let figure: String
    let caption: String
    let value: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title3.weight(.medium)).foregroundStyle(Theme.muted)
            Text(figure).font(Theme.figure(34)).tracking(-1.5)
            ProgressView(value: min(value, 1)).tint(value >= 1 ? Theme.ok : Theme.accent)
            Text(caption).font(.body).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Last seven days as a barcode: one row per day, one bar per 15 minutes, 8 bars fill the 2 h goal.
struct WeekChart: View {
    let today: TimeInterval // passed in so the chart redraws as focus time grows
    private var days: [(label: String, seconds: TimeInterval, isToday: Bool)] {
        let f = DateFormatter(); f.dateFormat = "EEE"
        return (0..<7).reversed().map { back in
            let d = Calendar.current.date(byAdding: .day, value: -back, to: Date())!
            return (f.string(from: d).uppercased(), back == 0 ? today : Stats.seconds(on: d), back == 0)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last 7 days").font(.title3.weight(.medium)).foregroundStyle(Theme.muted)
            ForEach(days.indices, id: \.self) { i in
                let d = days[i], blocks = Int(d.seconds / 900)
                HStack(spacing: 8) {
                    Text(d.label).font(.system(size: 13, weight: d.isToday ? .bold : .regular, design: .monospaced))
                        .foregroundStyle(d.isToday ? .white : Theme.muted).frame(width: 40, alignment: .leading)
                    HStack(spacing: 3) {
                        ForEach(0..<12, id: \.self) { b in
                            Rectangle()
                                .fill(b < blocks ? (blocks >= 8 ? Theme.ok : Color.white) : Theme.line.opacity(0.35))
                                .frame(width: b == 7 ? 4 : 3) // the 8th bar marks the 2 h goal
                        }
                    }
                    .frame(height: 18)
                    Spacer(minLength: 4)
                    Text(hoursMinutes(d.seconds)).font(.system(size: 13, design: .monospaced)).foregroundStyle(Theme.muted)
                }
            }
            Text("One bar = 15 min. 8 bars = 2 h goal, green when met.").font(.body).foregroundStyle(Theme.muted)
            let n = Stats.currentStreak(today: today)
            Text(n > 0 ? "Streak: \(n) \(n == 1 ? "day" : "days") in a row with 2 h." : "Reach 2 h today to start a streak.")
                .font(.body).foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus time for the last 7 days")
    }
}

/// Still binary field for the gaps around the Focus panels. Deterministic and never animated.
struct BinaryField: View {
    var body: some View {
        Canvas { ctx, size in
            let rowHeight: CGFloat = 18
            let cols = Int(size.width / 8.5) + 1
            for r in 0...Int(size.height / rowHeight) {
                var line = ""
                for c in 0..<cols {
                    var h = UInt32(truncatingIfNeeded: (r &* 73_856_093) ^ (c &* 19_349_663))
                    h ^= h >> 13; h = h &* 0x5bd1_e995; h ^= h >> 15
                    line.append(h & 1 == 0 ? "0" : "1")
                }
                ctx.draw(Text(line).font(.system(size: 14, design: .monospaced)).foregroundColor(.white.opacity(0.09)),
                         at: CGPoint(x: 0, y: CGFloat(r) * rowHeight), anchor: .topLeading)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct FocusView: View {
    @EnvironmentObject var tracker: FocusTracker
    @AppStorage("studyLock") private var lockOn = true
    @State private var editingAllowed = false
    @State private var exiting = false

    private var color: Color { Theme.color(tracker.status) }

    private var hint: String {
        if tracker.cameraLost { return "Focus time is paused." }
        switch tracker.status {
        case .off: return "Start a session before you play a lesson video."
        case .present: return "You are at the screen. Focus time is counting."
        case .onBreak: return "Alarms are off and focus time is paused." + (lockOn ? " The study lock stays on." : "")
        case .distracted: return "Your head has been turned away for a while."
        case .away: return "No one is in front of the camera. Focus time is paused."
        }
    }

    private func countdown(to end: Date) -> String {
        let left = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
        return "\(left / 60):" + String(format: "%02d", left % 60)
    }

    @ViewBuilder private var breakButton: some View {
        if let end = tracker.breakEnd {
            Button("End break (\(countdown(to: end)) left)") { tracker.endBreak() }
        } else if Breaks.left(focused: tracker.sessionFocus, used: tracker.breaksUsed) > 0 {
            Button("Take a 5 min break") { tracker.takeBreak() }.disabled(tracker.cameraLost)
        } else {
            let wait = Breaks.every * Double(tracker.breaksUsed + 1) - tracker.sessionFocus
            Button("Break in \(Int((wait / 60).rounded(.up))) min of focus") {}.disabled(true)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
                Panel(border: tracker.status == .away || tracker.status == .distracted ? color : Theme.line) {
                    HStack(spacing: 8) {
                        SeverityTag(text: tracker.running ? "Session on" : "No session", color: tracker.running ? Theme.accent : Theme.muted)
                        if let since = tracker.since {
                            Text("since \(since.formatted(date: .omitted, time: .shortened))")
                                .font(.title3.monospaced()).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        if tracker.stopLocked { Image(systemName: "lock.fill").foregroundStyle(Theme.muted).help(tracker.unlockHint) }
                    }
                    HStack(spacing: 12) {
                        Image(systemName: tracker.status.symbol).font(.system(size: 38, weight: .semibold)).foregroundStyle(color)
                        Text(tracker.status.rawValue).font(.system(size: 56, weight: .bold)).foregroundStyle(tracker.status == .off ? .white : color)
                    }
                    .accessibilityElement(children: .combine)
                    Text(hint).foregroundStyle(Theme.muted)
                    if let banner = tracker.banner {
                        let alarm = tracker.status == .away || tracker.status == .distracted
                        Label(banner, systemImage: alarm ? "exclamationmark.octagon.fill" : "info.circle")
                            .font(.body.weight(alarm ? .bold : .regular))
                            .foregroundStyle(alarm ? Color.black : .white)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(alarm ? color : Color.white.opacity(0.1))
                    }
                    if let error = tracker.cameraError { Text(error).foregroundStyle(Theme.critical) }
                    HStack {
                        Button(tracker.running ? "Stop session" : "Start focus session") {
                            tracker.running ? tracker.stop() : tracker.start()
                        }
                        .buttonStyle(PrimaryButton())
                        .disabled(tracker.stopLocked || tracker.starting)
                        .keyboardShortcut(.defaultAction)
                        Button("Calibrate") { tracker.calibrate() }
                            .disabled(!tracker.running || tracker.breakEnd != nil)
                            .help("Sit the way you study, look at the video, then press Calibrate.")
                        if tracker.running { breakButton }
                    }
                    if tracker.stopLocked {
                        Text(tracker.unlockHint).font(.body).foregroundStyle(Theme.muted)
                        if let end = tracker.exitAt {
                            Button("Keep studying (session ends in \(countdown(to: end)))") { tracker.cancelExit() }
                        } else {
                            Button("Emergency exit") { exiting = true }
                        }
                    }
                }
                Panel {
                    HStack(spacing: 20) {
                        Meter(title: "Today", figure: hoursMinutes(tracker.todaySeconds),
                              caption: tracker.todaySeconds >= dailyGoal ? "2 h daily goal reached"
                                  : "of your 2 h daily goal · \(hoursMinutes(dailyGoal - tracker.todaySeconds)) left",
                              value: tracker.todaySeconds / dailyGoal)
                        Meter(title: "Last 7 days", figure: hoursMinutes(tracker.weekSeconds),
                              caption: "of your 15 h goal", value: tracker.weekSeconds / (15 * 3600))
                    }
                }
                Panel {
                    Toggle("Study lock: block other apps and sites during a session", isOn: $lockOn)
                        .onChange(of: lockOn) { tracker.applyLock() }
                    HStack {
                        Button("Allowed apps and sites…") { editingAllowed = true }
                        Button("Test alarm") { Klaxon.play() }
                    }
                }
                .disabled(tracker.stopLocked)
            }
            VStack(alignment: .leading, spacing: 16) {
                Panel {
                    if tracker.running {
                        CameraPreview(session: tracker.session)
                            .frame(height: 158)
                            .clipShape(Rectangle())
                        Text("Tip: sit the way you study, look at the screen, press Calibrate once.")
                            .font(.body).foregroundStyle(Theme.muted)
                    } else {
                        Image(systemName: "video.slash").font(.title2).foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, minHeight: 120)
                            .background(Theme.ground, in: Rectangle())
                    }
                    Text("The camera runs only during a session. Frames are checked on this Mac and never saved or sent.")
                        .font(.body).foregroundStyle(Theme.muted)
                }
                Panel { WeekChart(today: tracker.todaySeconds) }
                if !tracker.events.isEmpty {
                    Panel {
                        ForEach(tracker.events) { e in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(e.time, format: .dateTime.hour().minute()).monospaced().foregroundStyle(Theme.muted)
                                SeverityTag(text: e.level.rawValue, color: Theme.color(e.level))
                                Text(e.text).lineLimit(2)
                            }
                            .font(.title3)
                        }
                    }
                }
            }
            .frame(width: 360)
        }
        .padding(20)
        .frame(maxWidth: 1200) // full-screen windows: keep panels at a readable width, centred
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(BinaryField())
        .sheet(isPresented: $editingAllowed) { AllowedListView() }
        .sheet(isPresented: $exiting) { EmergencyExitView() }
    }
}

struct EmergencyExitView: View {
    @EnvironmentObject var tracker: FocusTracker
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Emergency exit").font(.title2.bold())
            Text("Only for real emergencies. Type this sentence. The session then ends after 2 minutes, and you can still change your mind.")
                .font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(EmergencyExit.sentence)
            TextField("", text: $typed).textFieldStyle(.roundedBorder).accessibilityLabel(EmergencyExit.sentence)
            HStack {
                Button("Keep studying") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("End in 2 minutes") { tracker.startExit(); dismiss() }.disabled(!EmergencyExit.confirmed(typed))
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}

struct AllowedListView: View {
    @AppStorage("allowedApps") private var appsRaw = StudyRules.defaultApps
    @AppStorage("allowedSites") private var sitesRaw = StudyRules.defaultSites
    @Environment(\.dismiss) private var dismiss

    /// Open apps the lock would block unless they are allowed here.
    private var apps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && StudyRules.blocks(app: $0.bundleIdentifier ?? StudyRules.ownID, allowed: []) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private func allowed(_ id: String) -> Binding<Bool> {
        Binding(get: { StudyRules.list(appsRaw).contains(id.lowercased()) }, set: { on in
            var s = StudyRules.list(appsRaw)
            if on { s.insert(id.lowercased()) } else { s.remove(id.lowercased()) }
            appsRaw = s.sorted().joined(separator: ",")
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Allowed during a session").font(.title2.bold())
            Text("Apps").font(.headline)
            Text("Finder, Notes, Terminal and System Settings are always allowed. Open an app to see it here.")
                .font(.body).foregroundStyle(.secondary)
            List(apps, id: \.processIdentifier) { app in
                Toggle(app.localizedName ?? app.bundleIdentifier ?? "App", isOn: allowed(app.bundleIdentifier ?? ""))
            }
            .frame(height: 170)
            Text("Sites").font(.headline)
            Text("Separate with commas. Subdomains count too. Tabs are checked in Safari and Chrome.")
                .font(.body).foregroundStyle(.secondary)
            TextEditor(text: $sitesRaw).font(.body.monospaced()).frame(height: 110)
            HStack {
                Button("Reset to course sites") { sitesRaw = StudyRules.defaultSites }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer // layer-hosting view: set the layer before wantsLayer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct MenuContent: View {
    @EnvironmentObject var tracker: FocusTracker
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Status: \(tracker.status.rawValue)")
        Text("Today: \(hoursMinutes(tracker.todaySeconds)) focused")
        Divider()
        Button(tracker.running ? "Stop session" : "Start focus session") {
            tracker.running ? tracker.stop() : tracker.start()
        }
        .disabled(tracker.stopLocked)
        if tracker.stopLocked { Text(tracker.unlockHint) }
        Button("Open CyberPath") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button("Quit CyberPath") { NSApp.terminate(nil) }.disabled(tracker.stopLocked)
    }
}

// MARK: Tasks

struct MoveProgressView: View {
    @EnvironmentObject var tracker: FocusTracker
    @Environment(\.dismiss) private var dismiss
    @State private var text = Progress.current.text
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Move your progress").font(.title2.bold())
            Text("This text holds your ticked tasks, focus time and quiz results. Copy it, send it to yourself, and paste it here in CyberPath on the other device. You can also keep it as a backup.")
                .font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $text).font(.body.monospaced()).frame(height: 150).accessibilityLabel("Your progress")
            if !message.isEmpty { Text(message).font(.body).foregroundStyle(.secondary) }
            HStack {
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    message = "Copied."
                }
                Button("Add the pasted progress") {
                    if tracker.stopLocked { message = "Finish today's locked session first." } // pasted focus time would open the lock
                    else if Progress.add(text) { message = "Added. Nothing you already had was removed." }
                    else { message = "This is not CyberPath progress. Paste the whole text." }
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560)
    }
}

struct RoadmapView: View {
    @State private var moving = false
    @AppStorage("doneTasks") private var doneRaw = ""

    private var done: Set<String> { Set(doneRaw.split(separator: ",").map(String.init)) }

    private func toggle(_ id: String) {
        var d = done
        if d.contains(id) { d.remove(id) } else { d.insert(id) }
        doneRaw = d.sorted().joined(separator: ",")
    }

    var body: some View {
        let all = Roadmap.phases.flatMap(\.tasks)
        let count = all.filter { done.contains($0.id) }.count
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(count) of \(all.count) roadmap tasks done").font(.title3.weight(.semibold))
                        Spacer()
                        if let now = Roadmap.phases.first(where: { $0.tasks.contains { !done.contains($0.id) } }) {
                            SeverityTag(text: "Now: \(now.title)", color: Theme.accent)
                        }
                    }
                    ProgressView(value: Double(count), total: Double(all.count)).tint(Theme.accent)
                    Button("Move progress to another device…") { moving = true }
                }
                .padding(.vertical, 6)
            }
            ForEach(Roadmap.phases) { phase in
                let doneHere = phase.tasks.filter { done.contains($0.id) }.count
                Section {
                    ForEach(phase.tasks) { task in
                        HStack {
                            Toggle(task.title, isOn: Binding(get: { done.contains(task.id) }, set: { _ in toggle(task.id) }))
                                .toggleStyle(.checkbox)
                            Spacer()
                            if let u = task.url, let url = URL(string: u) { Link("Open", destination: url) }
                        }
                        .foregroundStyle(done.contains(task.id) ? Theme.muted : .primary)
                    }
                } header: {
                    HStack {
                        Text("\(phase.title) · \(phase.dates)")
                        Spacer()
                        SeverityTag(text: "\(doneHere)/\(phase.tasks.count)",
                                    color: doneHere == phase.tasks.count ? Theme.ok : doneHere > 0 ? Theme.accent : Theme.muted)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .sheet(isPresented: $moving) { MoveProgressView() }
    }
}

// MARK: Exercises

struct QuizView: View {
    @State private var order = Quiz.pick(missedOnly: false)
    @State private var practice = false // only the questions missed before; does not change the best score
    @State private var index = 0
    @State private var picked: Int?
    @State private var score = 0
    @AppStorage("bestQuizScore") private var best = 0

    private func start(missedOnly: Bool) {
        practice = missedOnly
        order = Quiz.pick(missedOnly: missedOnly)
        index = 0
        score = 0
        picked = nil
    }

    @ViewBuilder private var practiceButton: some View {
        let n = Quiz.missed.count
        if n > 0 { Button("Practice missed questions (\(n))") { start(missedOnly: true) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if index < order.count {
                let q = order[index]
                VStack(alignment: .leading, spacing: 6) {
                    Text("Question \(index + 1) of \(order.count) · Score \(score) · Best \(best)")
                        .font(.title3.monospaced()).foregroundStyle(Theme.muted)
                    ProgressView(value: Double(index), total: Double(order.count)).tint(Theme.accent)
                }
                .frame(maxWidth: 620)
                Text(q.question).font(.title2.bold()).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 620, alignment: .leading)
                ForEach(q.options.indices, id: \.self) { i in
                    Button {
                        guard picked == nil else { return }
                        picked = i
                        if i == q.answer { score += 1 }
                        Quiz.missed = Quiz.missed.filter { $0 != q.question } + (i == q.answer ? [] : [q.question])
                    } label: {
                        HStack {
                            Text(q.options[i])
                            Spacer()
                            if picked != nil, i == q.answer {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.ok)
                            } else if picked == i {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.critical)
                            }
                        }
                        .padding(.vertical, 8).padding(.horizontal, 12)
                        .frame(maxWidth: 620, alignment: .leading)
                        .background(Theme.panel, in: Rectangle())
                        .overlay(Rectangle().strokeBorder(
                            picked != nil && i == q.answer ? Theme.ok : picked == i ? Theme.critical : Theme.line))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if picked != nil {
                    Text(q.why).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button("Next") {
                        picked = nil
                        index += 1
                        if index == order.count, !practice { best = max(best, score) }
                    }
                    .keyboardShortcut(.defaultAction)
                } else if index == 0, !practice {
                    practiceButton
                }
            } else {
                Text("Done: \(score) of \(order.count) correct").font(.title.bold())
                Text("Best score: \(best)").foregroundStyle(.secondary)
                HStack {
                    Button("Try again") { start(missedOnly: false) }
                    practiceButton
                }
            }
            Spacer()
        }
        .padding(20)
    }
}

// MARK: Reminders

struct RemindersView: View {
    @AppStorage("remindHour") private var hour = 19
    @AppStorage("remindMinute") private var minute = 0
    @State private var message = ""
    @State private var on = false

    var body: some View {
        Form {
            Section("Daily study reminder") {
                DatePicker("Time", selection: Binding(
                    get: { Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? Date() },
                    set: {
                        let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                        hour = c.hour ?? 19
                        minute = c.minute ?? 0
                    }), displayedComponents: .hourAndMinute)
                HStack {
                    Button("Turn on reminders") { Reminders.schedule(hour: hour, minute: minute) { on = $0; message = $1 } }
                    if on { Button("Turn off reminders") { Reminders.turnOff(); on = false; message = "Reminders are off." } }
                }
                if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
            }
            Section("Roadmap dates") {
                ForEach(Reminders.fixed) { r in
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.date, format: .dateTime.day().month().year())
                            .frame(width: 110, alignment: .leading)
                        Text(r.text)
                    }
                    .foregroundStyle(r.date < Date() ? .secondary : .primary)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onAppear {
            Reminders.current { time in
                on = time != nil
                message = time.map { Reminders.summary(hour: $0.hour, minute: $0.minute) } ?? "Reminders are off."
            }
        }
    }
}

// MARK: Links

struct LinksView: View {
    var body: some View {
        List(Links.groups) { group in
            Section(group.title) {
                ForEach(group.links) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Link(item.name, destination: URL(string: item.url)!).foregroundStyle(Theme.accent)
                        Text(item.url).font(.body).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
}
