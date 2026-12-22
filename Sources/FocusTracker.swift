import AppKit
import AVFoundation
import UserNotifications
import Vision

enum Presence: String {
    case off = "Off", present = "Focused", onBreak = "Break", distracted = "Distracted", away = "Away"

    var symbol: String {
        switch self {
        case .off: return "moon.zzz"
        case .present: return "eye"
        case .onBreak: return "pause"
        case .distracted: return "exclamationmark.triangle"
        case .away: return "person.fill.questionmark"
        }
    }
}

enum Sample {
    case noFace
    case face(yaw: Double, pitch: Double) // radians, from Vision
}

/// Pure focus logic, kept free of the camera so `--selftest` can check it.
struct FocusState {
    var awayAfter: TimeInterval = 10       // no face this long = Away
    var distractedAfter: TimeInterval = 8  // looking away this long = Distracted
    var maxYaw = 0.45                      // about 26 degrees left/right of calibrated pose
    var maxPitch = 0.35                    // about 20 degrees up/down (phone in lap)
    var realertEvery: TimeInterval = 60
    var baselineYaw = 0.0, baselinePitch = 0.0

    private(set) var status: Presence = .present
    private(set) var focusedSeconds: TimeInterval = 0
    private var pending: TimeInterval = 0  // unconfirmed focus time while the user is not looking
    private var turned = false             // a turned face was seen since the last look at the screen
    private var noFaceSince: Date?
    private var lookAwaySince: Date?
    private var lastAlert: Date?
    private var lastTick: Date?

    /// Forgets what happened before a break, so its end does not count as time away.
    mutating func restart(at now: Date) {
        status = .present; pending = 0; turned = false; lastTick = now
        noFaceSince = nil; lookAwaySince = nil; lastAlert = nil
    }

    /// Feeds one camera sample. Returns an alert message when the user should be warned.
    mutating func update(_ sample: Sample, at now: Date) -> String? {
        // Gaps over 2 s (Mac asleep, camera stall) are not counted as focus time.
        if let last = lastTick, status == .present { pending += min(now.timeIntervalSince(last), 2) }
        lastTick = now

        var looking = false, faceSeen = false
        if case let .face(yaw, pitch) = sample {
            faceSeen = true
            looking = abs(yaw - baselineYaw) <= maxYaw && abs(pitch - baselinePitch) <= maxPitch
        }
        if looking {
            noFaceSince = nil; lookAwaySince = nil; turned = false
        } else {
            if faceSeen, status == .away { lookAwaySince = nil } // just came back: allow the full 8 s to settle
            // A bowed head often flickers between "turned" and "no face", so both keep the look-away clock running.
            if lookAwaySince == nil { lookAwaySince = now }
            if faceSeen { noFaceSince = nil; turned = true } else if noFaceSince == nil { noFaceSince = now }
        }

        var next = Presence.present
        if let s = noFaceSince, now.timeIntervalSince(s) >= awayAfter { next = .away }
        else if turned, let s = lookAwaySince, now.timeIntervalSince(s) >= distractedAfter { next = .distracted }
        // A short glance away counts once the user looks back. Time that ends in Away or Distracted never counts.
        if looking { focusedSeconds += pending; pending = 0 } else if next != .present { pending = 0 }

        defer { status = next }
        guard next != .present else { lastAlert = nil; return nil }
        let due = next != status || lastAlert.map { now.timeIntervalSince($0) >= realertEvery } ?? true
        guard due else { return nil }
        lastAlert = now
        return next == .away ? "You left the camera. Come back and keep studying." : "You look distracted. Eyes back on the lesson."
    }

    static func selfTest() {
        let t0 = Date(timeIntervalSince1970: 0)
        var s = FocusState()
        var alerts: [String] = []
        func run(_ sample: Sample, _ from: Int, _ to: Int) {
            for i in from..<to { if let a = s.update(sample, at: t0 + TimeInterval(i)) { alerts.append(a) } }
        }
        run(.face(yaw: 0, pitch: 0), 0, 30)
        precondition(s.status == .present && alerts.isEmpty, "looking at screen should be Focused")
        precondition(abs(s.focusedSeconds - 29) < 0.01, "29 s focused, got \(s.focusedSeconds)")

        run(.noFace, 30, 45)                     // leaves at t=30
        precondition(s.status == .away && alerts.count == 1, "Away after 10 s, one alert")
        run(.noFace, 45, 101)
        precondition(alerts.count == 2, "re-alert 60 s after first Away alert")

        run(.face(yaw: 0, pitch: 0), 101, 105)
        precondition(s.status == .present, "back to Focused")
        run(.face(yaw: 0, pitch: 0.8), 105, 114) // looks down at a phone
        precondition(s.status == .distracted && alerts.count == 3, "Distracted after 8 s, one alert")
        run(.face(yaw: 0, pitch: 0.8), 114, 120)
        precondition(alerts.count == 3, "no repeat alert inside 60 s")

        var c = FocusState()
        c.baselineYaw = 0.5                      // camera off to one side
        _ = c.update(.face(yaw: 0.6, pitch: 0), at: t0)
        _ = c.update(.face(yaw: 0.6, pitch: 0), at: t0 + 20)
        precondition(c.status == .present, "calibrated pose counts as Focused")

        // Time away never counts, a short glance does, and a flickering bowed head is still a look away.
        let straight = Sample.face(yaw: 0, pitch: 0), down = Sample.face(yaw: 0, pitch: 0.8)
        func feed(_ samples: [Sample]) -> FocusState {
            var f = FocusState()
            for (i, x) in samples.enumerated() { _ = f.update(x, at: t0 + TimeInterval(i)) }
            return f
        }
        func fill(_ n: Int, _ x: Sample) -> [Sample] { Array(repeating: x, count: n) }
        precondition(feed(fill(11, straight) + fill(30, .noFace) + [straight]).focusedSeconds == 10, "an absence adds nothing")
        precondition(feed(fill(11, straight) + fill(30, down) + [straight]).focusedSeconds == 10, "looking at a phone adds nothing")
        precondition(feed(fill(11, straight) + fill(4, down) + [straight]).focusedSeconds == 15, "a 4 s glance counts")
        precondition(feed([straight] + (0..<12).map { $0 % 2 == 0 ? down : .noFace }).status == .distracted, "face flickering in and out while looking down")
        precondition(feed([straight] + fill(20, .noFace) + fill(5, down)).status == .present, "8 s to settle after coming back")
        var rested = feed(fill(11, straight) + fill(3, .noFace))
        rested.restart(at: t0 + 400)
        _ = rested.update(.noFace, at: t0 + 401)
        precondition(rested.status == .present && rested.focusedSeconds == 10, "a break is not time away and adds nothing")
        print("FocusState self-test passed")
    }
}

/// Notices when the camera stops delivering frames (unplugged, taken by another app, frozen).
struct CameraWatch {
    static let lostAfter: TimeInterval = 5    // seconds without a frame before the session says the camera failed
    static let unlockAfter: TimeInterval = 60 // then Stop unlocks, because 2 h can't be reached without a camera
    private var lastFrame: Date, lastCheck: Date
    init(_ now: Date) { lastFrame = now; lastCheck = now }
    mutating func frame(_ now: Date) { lastFrame = now }
    /// Seconds without a new frame. Time the Mac slept is left out.
    mutating func silent(_ now: Date) -> TimeInterval {
        let gap = now.timeIntervalSince(lastCheck)
        if gap > 5 { lastFrame = min(now, lastFrame + gap) }
        lastCheck = now
        return now.timeIntervalSince(lastFrame)
    }
}

/// Breaks: each 25 minutes of focus in a session earns one 5-minute break. The study lock stays on.
enum Breaks {
    static let every: TimeInterval = 25 * 60, length: TimeInterval = 5 * 60
    static func left(focused: TimeInterval, used: Int) -> Int { Int(focused / every) - used }
}

/// Days in a row that reached the daily goal. Today only adds to it, so the streak is not lost before the day is over.
func streak(_ secondsBack: (Int) -> TimeInterval) -> Int {
    var n = secondsBack(0) >= dailyGoal ? 1 : 0, back = 1
    while secondsBack(back) >= dailyGoal { n += 1; back += 1 }
    return n
}

/// Emergency exit: typing the sentence starts a wait, then the session ends. Slow enough that it is never the easy way out.
enum EmergencyExit {
    static let sentence = "I am ending my study session early"
    static let wait: TimeInterval = 120
    static func confirmed(_ typed: String) -> Bool {
        let words = typed.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return (words.hasSuffix(".") ? String(words.dropLast()) : words) == sentence.lowercased()
    }
}

/// The lock belongs to the day it started, so it ends at midnight even though a new day's total starts at 0.
func lockHolds(running: Bool, lockOn: Bool, lockDay: String?, day: String, seconds: TimeInterval, cameraSilent: TimeInterval) -> Bool {
    running && lockOn && lockDay == day && seconds < dailyGoal && cameraSilent < CameraWatch.unlockAfter
}

func lockSelfTest() {
    let t0 = Date(timeIntervalSince1970: 0)
    var w = CameraWatch(t0)
    for i in 1...70 { _ = w.silent(t0 + Double(i)) }
    precondition(w.silent(t0 + 70) == 70, "70 s without a frame")
    w.frame(t0 + 70)
    precondition(w.silent(t0 + 71) == 1, "camera back")
    precondition(w.silent(t0 + 4000) == 1, "sleep is not a camera failure")
    func holds(running: Bool = true, on: Bool = true, day: String = "a", seconds: Double = 10, silent: Double = 0) -> Bool {
        lockHolds(running: running, lockOn: on, lockDay: "a", day: day, seconds: seconds, cameraSilent: silent)
    }
    precondition(holds() && holds(silent: 59))
    precondition(!holds(day: "b", seconds: 0), "ends at midnight")
    precondition(!holds(seconds: dailyGoal), "ends at 2 h")
    precondition(!holds(silent: 60), "a dead camera unlocks Stop after 60 s")
    precondition(!holds(running: false) && !holds(on: false))
    precondition(EmergencyExit.confirmed(" i am ending my  study session early. ") && !EmergencyExit.confirmed("") && !EmergencyExit.confirmed("I am ending"))
    precondition(Breaks.left(focused: 1499, used: 0) == 0 && Breaks.left(focused: 1500, used: 0) == 1)
    precondition(Breaks.left(focused: 3100, used: 1) == 1 && Breaks.left(focused: 1500, used: 1) == 0)
    func days(_ list: [Double]) -> (Int) -> Double { { $0 < list.count ? list[$0] : 0 } }
    precondition(streak(days([7200, 7200, 100, 7200])) == 2 && streak(days([10, 7200, 7200])) == 2 && streak(days([])) == 0)
    print("Lock self-test passed")
}

/// Fixed formats need a fixed locale: the 12-hour clock setting can otherwise change or break them.
func fixedFormat(_ format: String) -> DateFormatter {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = format
    return f
}

/// Seconds of focus per day, stored on this Mac only.
let dailyGoal: TimeInterval = 2 * 3600

enum Stats {
    private static func key(_ d: Date) -> String { "focus-" + fixedFormat("yyyy-MM-dd").string(from: d) }
    static func add(_ seconds: TimeInterval, on day: Date = Date()) {
        let k = key(day)
        UserDefaults.standard.set(UserDefaults.standard.double(forKey: k) + seconds, forKey: k)
    }
    static func seconds(on day: Date) -> TimeInterval { UserDefaults.standard.double(forKey: key(day)) }
    /// Every stored day, as "2026-12-21": seconds.
    static func all() -> [String: Double] {
        var days: [String: Double] = [:]
        for (k, v) in UserDefaults.standard.dictionaryRepresentation() where k.hasPrefix("focus-") {
            if let s = v as? Double { days[String(k.dropFirst(6))] = s.rounded() }
        }
        return days
    }
    static func currentStreak(today: TimeInterval) -> Int {
        streak { $0 == 0 ? today : seconds(on: Calendar.current.date(byAdding: .day, value: -$0, to: Date())!) }
    }
    static func lastSevenDays() -> TimeInterval {
        (0..<7).reduce(0) { $0 + seconds(on: Calendar.current.date(byAdding: .day, value: -$1, to: Date())!) }
    }
}

/// Harsh two-tone klaxon, synthesized so it needs no sound file: 740/523 Hz with odd harmonics, 1.8 s.
enum Klaxon {
    private static let engine = AVAudioEngine()
    private static let player = AVAudioPlayerNode()
    private static var ready = false
    static let buffer: AVAudioPCMBuffer = {
        let rate = 44_100.0, seconds = 1.8, step = 0.3
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * seconds))!
        b.frameLength = b.frameCapacity
        let out = b.floatChannelData![0]
        var phase = 0.0
        for i in 0..<Int(b.frameLength) {
            let t = Double(i) / rate
            phase += 2 * .pi * (Int(t / step) % 2 == 0 ? 740 : 523) / rate
            let wave = sin(phase) + 0.5 * sin(3 * phase) + 0.3 * sin(5 * phase) // odd harmonics = buzzy, alarm-like
            let fade = min(1, t.truncatingRemainder(dividingBy: step) / 0.01) * min(1, (seconds - t) / 0.05) // no clicks
            out[i] = Float(max(-1, min(1, wave)) * 0.5 * fade)
        }
        return b
    }()

    static func play() {
        if !ready {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
            ready = (try? engine.start()) != nil
            if !ready { NSSound(named: "Basso")?.play(); return }
        }
        player.stop()
        player.scheduleBuffer(buffer)
        player.play()
    }

    static func selfTest() {
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
        let peak = samples.map { abs($0) }.max() ?? 0
        precondition(peak > 0.3 && peak <= 0.5, "klaxon must be loud but never clip, peak \(peak)")
        print("Klaxon self-test passed")
    }
}

enum Alerts {
    /// harsh: the klaxon for leaving or looking away; gentle chime for good news like a reached goal.
    static func fire(_ text: String, harsh: Bool = true) {
        if harsh { Klaxon.play() } else { NSSound(named: "Glass")?.play() }
        NSApp.requestUserAttention(.criticalRequest)
        let c = UNMutableNotificationContent()
        c.title = "CyberPath focus"
        c.body = text
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}

/// One line in the Focus tab's event log, tagged by severity like a SOC alert.
struct FocusEvent: Identifiable {
    enum Level: String { case info = "INFO", medium = "MED", high = "HIGH" }
    let id = UUID()
    let time = Date()
    let level: Level
    let text: String
}

final class FocusTracker: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published private(set) var status: Presence = .off
    @Published private(set) var todaySeconds = Stats.seconds(on: Date())
    @Published private(set) var weekSeconds = Stats.lastSevenDays()
    @Published var banner: String?
    @Published var cameraError: String?
    @Published private(set) var events: [FocusEvent] = []
    @Published private(set) var since: Date?
    @Published private(set) var starting = false
    @Published private(set) var cameraLost = false
    @Published private var cameraSilent: TimeInterval = 0
    private var watch = CameraWatch(Date())
    private var lastRetry = Date.distantPast
    private var timer: Timer?
    private var lockDay: String?
    @Published private(set) var exitAt: Date?
    @Published private(set) var breakEnd: Date?
    @Published private(set) var breaksUsed = 0
    @Published private(set) var sessionFocus: TimeInterval = 0
    private var paused = false           // touched only on `queue`

    func log(_ level: FocusEvent.Level, _ text: String) {
        events.insert(FocusEvent(level: level, text: text), at: 0)
        if events.count > 6 { events.removeLast() }
    }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "cyberpath.camera")
    private var state = FocusState()      // touched only on `queue`
    private var lastPose = (yaw: 0.0, pitch: 0.0)
    private var lastProcessed = Date.distantPast
    private var configured = false
    private var activity: NSObjectProtocol?
    private lazy var lock = StudyLock { [weak self] text in self?.banner = text; self?.log(.medium, text); Alerts.fire(text) }

    var running: Bool { status != .off }

    // Relaunch guard: while a locked session runs, a watcher process reopens CyberPath if it is
    // force quit, and the session resumes. The file holds today's date so the lock ends at midnight.
    static let lockFile = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/CyberPath/session-lock")
    private static var today: String { fixedFormat("yyyy-MM-dd").string(from: Date()) }
    static var lockedToday: Bool { (try? String(contentsOf: lockFile, encoding: .utf8)) == today }
    private var watcherStarted = false

    override init() {
        super.init()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.everySecond() }
        if Self.lockedToday { DispatchQueue.main.async { self.start() } } // reopened after a force quit
    }

    func armRelaunch() {
        try? FileManager.default.createDirectory(at: Self.lockFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Self.today.write(to: Self.lockFile, atomically: true, encoding: .utf8)
        guard !watcherStarted else { return }
        watcherStarted = true
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", """
            while kill -0 "$1" 2>/dev/null; do sleep 2; done
            [ "$(cat "$2" 2>/dev/null)" = "$(date +%Y-%m-%d)" ] && open "$3"
            """, "sh", String(ProcessInfo.processInfo.processIdentifier), Self.lockFile.path, Bundle.main.bundlePath] // this copy, not another build
        try? p.run()
    }

    static func disarmRelaunch() { try? FileManager.default.removeItem(at: lockFile) }
    /// With the study lock on, a session cannot be stopped or the app quit before today's 2 h.
    var stopLocked: Bool {
        lockHolds(running: running, lockOn: StudyLock.enabled, lockDay: lockDay, day: Self.today, seconds: todaySeconds, cameraSilent: cameraSilent)
    }
    var unlockHint: String { "Stop unlocks after 2 h of focus today (\(hoursMinutes(dailyGoal - todaySeconds)) left)." }

    private func refreshTotals() {
        let today = Stats.seconds(on: Date()), week = Stats.lastSevenDays()
        if today != todaySeconds { todaySeconds = today } // publish only real changes, so the views stay still
        if week != weekSeconds { weekSeconds = week }
    }

    private func everySecond() {
        guard running else { refreshTotals(); return } // a new day starts at 0 even if the app stayed open
        let now = Date()
        if let end = breakEnd { // nobody has to be at the screen; the camera check starts fresh afterwards
            watch = CameraWatch(now)
            cameraSilent = 0
            checkExit()
            if now >= end {
                endBreak()
                banner = "Break is over. Back to the lesson."
                Alerts.fire("Break is over. Back to the lesson.", harsh: false)
            }
            return
        }
        let silent = watch.silent(now)
        cameraSilent = silent
        checkExit()
        guard silent >= CameraWatch.lostAfter else { return }
        if !cameraLost {
            cameraLost = true
            status = .away
            lastRetry = now
            banner = nil
            cameraError = "The camera stopped working. Focus time is paused while CyberPath tries to reconnect. If it stays off for 1 minute, Stop unlocks."
            log(.high, "Camera stopped")
            Alerts.fire("The camera stopped working. Focus time is paused.")
        } else if now.timeIntervalSince(lastRetry) >= 5 {
            lastRetry = now
            queue.async { self.reopenCamera() }
        }
    }

    func takeBreak() {
        guard running, breakEnd == nil, !cameraLost, Breaks.left(focused: sessionFocus, used: breaksUsed) > 0 else { return }
        breaksUsed += 1
        breakEnd = Date() + Breaks.length
        status = .onBreak
        banner = nil
        log(.info, "Break started")
        queue.async { self.paused = true }
    }

    func endBreak() {
        guard breakEnd != nil else { return }
        breakEnd = nil
        status = .present
        banner = nil
        log(.info, "Break over")
        queue.async { self.state.restart(at: Date()); self.paused = false }
    }

    func startExit() {
        guard stopLocked else { return }
        exitAt = Date() + EmergencyExit.wait
        log(.medium, "Emergency exit started")
    }

    func cancelExit() {
        exitAt = nil
        log(.info, "Emergency exit cancelled")
    }

    private func checkExit() {
        guard let end = exitAt else { return }
        if !stopLocked { exitAt = nil } // the lock ended by itself meanwhile
        else if Date() >= end { exitAt = nil; log(.medium, "Session ended with the emergency exit"); stop() }
    }

    /// Matches the lock to its checkbox, when a session starts or the box is changed during one.
    func applyLock() {
        guard running else { return }
        lock.stop()
        guard StudyLock.enabled else { Self.disarmRelaunch(); return }
        lockDay = Self.today
        lock.start()
        if todaySeconds < dailyGoal { armRelaunch() }
    }

    func start() {
        guard !starting, !running else { return } // the menu and the button can both ask while the camera is still opening
        starting = true
        cameraError = nil
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in } // focus alerts need it
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                guard granted else {
                    self.starting = false
                    self.cameraError = "Camera access is off. Turn it on in System Settings > Privacy & Security > Camera > CyberPath."
                    return
                }
                self.queue.async { self.startSession() }
            }
        }
    }

    func stop() {
        queue.async {
            self.session.stopRunning()
            DispatchQueue.main.async {
                self.status = .off
                self.banner = nil
                self.lock.stop()
                self.since = nil
                self.exitAt = nil
                self.breakEnd = nil
                self.cameraError = nil
                self.cameraLost = false
                Self.disarmRelaunch()
                if let a = self.activity { ProcessInfo.processInfo.endActivity(a); self.activity = nil }
            }
        }
    }

    /// Saves the current head pose as "looking at the screen".
    func calibrate() {
        queue.async {
            self.state.baselineYaw = self.lastPose.yaw
            self.state.baselinePitch = self.lastPose.pitch
            UserDefaults.standard.set([self.lastPose.yaw, self.lastPose.pitch], forKey: "baseline")
            DispatchQueue.main.async { self.banner = "Calibrated: this pose now counts as focused." }
        }
    }

    /// Runs on `queue`. Returns false when there is no usable camera.
    private func configure() -> Bool {
        if configured { return true }
        guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.sessionPreset = .medium
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        configured = true
        return true
    }

    private func reopenCamera() {
        guard DispatchQueue.main.sync(execute: { running && cameraLost }) else { return } // stopped or recovered meanwhile
        session.stopRunning()
        configured = false
        if configure() { session.startRunning() }
    }

    private func startSession() {
        guard configure() else {
            DispatchQueue.main.async { self.cameraError = "No camera found."; self.starting = false }
            return
        }
        var fresh = FocusState()
        if let b = UserDefaults.standard.array(forKey: "baseline") as? [Double], b.count == 2 {
            fresh.baselineYaw = b[0]; fresh.baselinePitch = b[1]
        }
        state = fresh
        paused = false
        session.startRunning()
        DispatchQueue.main.async {
            self.activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Focus tracking")
            self.refreshTotals()
            self.watch = CameraWatch(Date())
            self.cameraSilent = 0
            self.cameraLost = false
            self.breakEnd = nil
            self.breaksUsed = 0
            self.sessionFocus = 0
            self.starting = false
            self.status = .present
            self.since = Date()
            self.log(.info, "Session started")
            self.applyLock()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = Date()
        guard now.timeIntervalSince(lastProcessed) >= 0.25, // 4 checks a second is plenty
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastProcessed = now
        if paused { return }

        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cvPixelBuffer: pixels, options: [:]).perform([request])
        let face = request.results?.max { $0.boundingBox.width < $1.boundingBox.width }

        let sample: Sample
        if let face {
            lastPose = (face.yaw?.doubleValue ?? 0, face.pitch?.doubleValue ?? 0)
            sample = .face(yaw: lastPose.yaw, pitch: lastPose.pitch)
        } else {
            sample = .noFace
        }

        let before = state.focusedSeconds
        let alert = state.update(sample, at: now)
        Stats.add(state.focusedSeconds - before)
        let newStatus = state.status, focused = state.focusedSeconds

        DispatchQueue.main.async {
            guard self.status != .off, self.breakEnd == nil else { return } // stopped or paused while this frame was in flight
            self.watch.frame(now)
            self.sessionFocus = focused
            if self.cameraLost {
                self.cameraLost = false
                self.cameraSilent = 0
                self.cameraError = nil
                self.log(.info, "Camera is back")
            }
            if newStatus != self.status {
                self.log(newStatus == .away ? .high : newStatus == .distracted ? .medium : .info, newStatus.rawValue)
            }
            self.status = newStatus
            let wasUnderGoal = self.todaySeconds < dailyGoal
            self.refreshTotals()
            if wasUnderGoal, self.todaySeconds >= dailyGoal { // fires once, the moment today's 2 h is reached
                self.banner = "Goal reached: 2 h of focus today."
                Self.disarmRelaunch()
                Alerts.fire("Goal reached: 2 h of focus today.", harsh: false)
            }
            if let alert { self.banner = alert; Alerts.fire(alert) }
            else if newStatus == .present, self.banner?.hasPrefix("You") == true { self.banner = nil }
        }
    }
}
