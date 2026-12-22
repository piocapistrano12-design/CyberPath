import SwiftUI
import UserNotifications

@main
struct CyberPathApp: App {
    @StateObject private var tracker = FocusTracker()
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        if CommandLine.arguments.contains("--selftest") { FocusState.selfTest(); lockSelfTest(); Progress.selfTest(); StudyRules.selfTest(); Klaxon.selfTest(); exit(0) }
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        Window("CyberPath", id: "main") {
            ContentView().environmentObject(tracker).onAppear { appDelegate.tracker = tracker }
        }
        MenuBarExtra {
            MenuContent().environmentObject(tracker).onAppear { appDelegate.tracker = tracker }
        } label: {
            Label(tracker.status.rawValue, systemImage: tracker.status.symbol).labelStyle(.titleAndIcon)
        }
    }
}

/// Blocks Cmd-Q while the study lock holds, but never a logout, restart or shutdown.
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var tracker: FocusTracker?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let systemQuit = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: kAEQuitReason) != nil
        if systemQuit { FocusTracker.disarmRelaunch() } // never reopen during logout or shutdown
        guard let t = tracker, t.stopLocked, !systemQuit else {
            FocusTracker.disarmRelaunch() // quitting is allowed here, so nothing may reopen CyberPath
            return .terminateNow
        }
        t.banner = t.unlockHint
        NSSound.beep()
        return .terminateCancel
    }
}

/// Shows banners even while CyberPath is the front app.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }
}

struct FixedReminder: Identifiable {
    let id: String
    let date: Date
    let text: String
}

enum Reminders {
    static let fixed: [FixedReminder] = [
        ("2026-12-15 09:00", "Apply for Coursera financial aid for the Google Cybersecurity Certificate."),
        ("2026-12-29 09:00", "TryHackMe 30% off Premium annual ends 31 December."),
        ("2026-12-30 09:00", "Only if you hold an ISC2 CC exam code: it expires 31 December."),
        ("2027-01-04 19:00", "Phase 1 starts: foundations, Cisco and IBM free badges."),
        ("2027-02-01 19:00", "Phase 2 starts: Google Cybersecurity Certificate."),
        ("2027-05-03 19:00", "Phase 3 starts: GRC Mastery."),
        ("2027-06-01 09:00", "Month 6: start applying for jobs, 5 to 10 a week."),
        ("2027-07-05 19:00", "Phase 4 starts: TryHackMe SOC Level 1."),
        ("2027-09-06 19:00", "Phase 5 starts: CompTIA Security+ SY0-801."),
    ].map { iso, text in
        FixedReminder(id: iso, date: fixedFormat("yyyy-MM-dd HH:mm").date(from: iso)!, text: text)
    }

    static func summary(hour: Int, minute: Int) -> String {
        String(format: "Reminders on: daily at %02d:%02d plus %d roadmap dates.", hour, minute, fixed.filter { $0.date > Date() }.count)
    }

    /// The scheduled daily time, or nil when reminders are off.
    static func current(completion: @escaping ((hour: Int, minute: Int)?) -> Void) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { all in
            let c = (all.first { $0.identifier == "daily" }?.trigger as? UNCalendarNotificationTrigger)?.dateComponents
            DispatchQueue.main.async { completion(c.map { ($0.hour ?? 0, $0.minute ?? 0) }) }
        }
    }

    static func turnOff() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }

    /// Replaces all scheduled reminders: one daily study reminder plus the future roadmap dates.
    static func schedule(hour: Int, minute: Int, completion: @escaping (Bool, String) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else {
                DispatchQueue.main.async { completion(false, "Notifications are off. Turn them on in System Settings > Notifications > CyberPath.") }
                return
            }
            center.removeAllPendingNotificationRequests()
            let daily = UNMutableNotificationContent()
            daily.title = "Study time"
            daily.body = "2 hours today (3 on Saturday). Open CyberPath and start a focus session."
            daily.sound = .default
            center.add(UNNotificationRequest(identifier: "daily", content: daily,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)))
            for r in fixed where r.date > Date() {
                let c = UNMutableNotificationContent()
                c.title = "CyberPath roadmap"
                c.body = r.text
                c.sound = .default
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: r.date)
                center.add(UNNotificationRequest(identifier: r.id, content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            }
            DispatchQueue.main.async {
                completion(true, summary(hour: hour, minute: minute))
            }
        }
    }
}
