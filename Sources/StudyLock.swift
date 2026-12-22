import AppKit

/// Pure study-lock rules, kept free of AppKit state so `--selftest` can check them.
enum StudyRules {
    static let ownID = "local.cyberpath.app"
    /// Apple apps stay allowed (Finder, Notes, Terminal, System Settings, password prompts) except these.
    static let distractingApple: Set<String> = [
        "com.apple.music", "com.apple.tv", "com.apple.mobilesms", "com.apple.facetime", "com.apple.photos",
        "com.apple.news", "com.apple.podcasts", "com.apple.ibooksx", "com.apple.appstore", "com.apple.games",
    ]
    /// Browsers for lessons, terminals and lab tools.
    static let defaultApps = "com.google.chrome,com.googlecode.iterm2,org.virtualbox.app.virtualbox,org.wireshark.wireshark,com.utmapp.utm"
    /// Every course site in the roadmap and links, plus Google for search and sign-in, and all of Qualys.
    static var defaultSites: String {
        let urls = Links.groups.flatMap(\.links).map(\.url) + Roadmap.phases.flatMap(\.tasks).compactMap(\.url)
        return Set(urls.compactMap { URL(string: $0)?.host }.map(clean) + ["google.com", "qualys.com"]).sorted().joined(separator: ", ")
    }

    /// "https://www.YouTube.com/x" -> "youtube.com", so pasted links work as site names.
    static func clean(_ s: String) -> String {
        var s = s.lowercased().trimmingCharacters(in: .whitespaces)
        if let r = s.range(of: "://") { s.removeSubrange(s.startIndex..<r.upperBound) }
        if let slash = s.firstIndex(of: "/") { s.removeSubrange(slash...) }
        if let port = s.range(of: ":\\d+$", options: .regularExpression) { s.removeSubrange(port) }
        return s.hasPrefix("www.") ? String(s.dropFirst(4)) : s
    }

    static func list(_ raw: String) -> Set<String> {
        Set(raw.split(whereSeparator: { $0 == "," || $0 == "\n" || $0 == " " }).map { clean(String($0)) }.filter { !$0.isEmpty })
    }

    static func blocks(app id: String, allowed: Set<String>) -> Bool {
        let id = id.lowercased()
        if id == ownID || allowed.contains(id) { return false }
        return id.hasPrefix("com.apple.") ? distractingApple.contains(id) : true
    }

    static func allows(url: String, sites: Set<String>) -> Bool {
        guard let u = URL(string: url), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), let h = u.host else {
            return true // new tab, browser settings and local files stay open
        }
        let host = clean(h)
        if host == "localhost" || host.allSatisfy({ $0.isNumber || $0 == "." }) { return true } // lab machines by IP
        return sites.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    static func selfTest() {
        let sites = list("coursera.org, tryhackme.com\nhttps://www.youtube.com/watch?v=1")
        precondition(allows(url: "https://www.coursera.org/learn/x", sites: sites))
        precondition(allows(url: "https://auth.tryhackme.com/login", sites: sites), "subdomains allowed")
        precondition(allows(url: "https://m.youtube.com/watch?v=2", sites: sites), "pasted link works as a site")
        precondition(!allows(url: "https://www.reddit.com/", sites: sites), "other sites blocked")
        precondition(!allows(url: "https://notcoursera.org/", sites: sites), "suffix must match a whole name")
        precondition(allows(url: "chrome://newtab/", sites: sites) && allows(url: "missing value", sites: sites))
        precondition(allows(url: "http://10.10.12.5/", sites: sites), "lab machine IPs allowed")
        let apps = list(defaultApps)
        precondition(!blocks(app: "com.google.Chrome", allowed: apps) && !blocks(app: "com.apple.finder", allowed: apps))
        precondition(blocks(app: "com.hnc.Discord", allowed: apps) && blocks(app: "com.apple.Music", allowed: apps))
        precondition(!blocks(app: "com.apple.Music", allowed: list("com.apple.Music")), "user can allow Music")
        precondition(!blocks(app: ownID, allowed: []))
        precondition(allows(url: "http://lab.example:8080/x", sites: list("lab.example:8080")), "a port in the list is ignored")
        precondition(list(defaultSites).isSuperset(of: ["coursera.org", "tryhackme.com", "youtube.com", "google.com"]))
        print("StudyRules self-test passed")
    }
}

/// While a focus session runs: hides apps that are not allowed and closes browser tabs on other sites.
final class StudyLock {
    private let onBlock: (String) -> Void
    private var observer: NSObjectProtocol?
    private var timer: Timer?
    private var checking = false
    private var lastAlert = Date.distantPast
    private var warnedPermission = false
    private let queue = DispatchQueue(label: "cyberpath.lock")

    init(onBlock: @escaping (String) -> Void) { self.onBlock = onBlock }

    static var enabled: Bool { UserDefaults.standard.object(forKey: "studyLock") as? Bool ?? true }
    private var apps: Set<String> { StudyRules.list(UserDefaults.standard.string(forKey: "allowedApps") ?? StudyRules.defaultApps) }
    private var sites: Set<String> { StudyRules.list(UserDefaults.standard.string(forKey: "allowedSites") ?? StudyRules.defaultSites) }

    func start() {
        guard observer == nil else { return }
        warnedPermission = false
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { self?.check(app, alert: true) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.checkTab() }
        NSWorkspace.shared.runningApplications.forEach { check($0, alert: false) } // hide what is already open
    }

    func stop() {
        if let o = observer { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        observer = nil
        timer?.invalidate()
        timer = nil
    }

    private func notify(_ text: String) {
        guard Date().timeIntervalSince(lastAlert) > 3 else { return } // one alert per burst of switching
        lastAlert = Date()
        onBlock(text)
    }

    private func check(_ app: NSRunningApplication, alert: Bool) {
        guard Self.enabled, app.activationPolicy == .regular, let id = app.bundleIdentifier,
              StudyRules.blocks(app: id, allowed: apps) else { return }
        app.hide()
        // An app still launching ignores the first hide, so try again until it sticks.
        for delay in [0.5, 1.5, 3.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { if !app.isHidden, !app.isTerminated { app.hide() } }
        }
        if alert { notify("\(app.localizedName ?? id) is blocked during your study session.") }
    }

    private static let tabNames = [
        "com.google.chrome": "active tab of front window", "com.brave.browser": "active tab of front window",
        "com.microsoft.edgemac": "active tab of front window", "com.apple.safari": "current tab of front window",
    ]

    private func checkTab() {
        guard Self.enabled, !checking, let front = NSWorkspace.shared.frontmostApplication,
              let id = front.bundleIdentifier, let tab = Self.tabNames[id.lowercased()] else { return }
        checking = true
        let sites = self.sites, name = front.localizedName ?? id
        queue.async {
            let tell = "tell application id \"\(id)\" to "
            let got = Self.osascript(tell + "get URL of \(tab)")
            var closed: String?
            if let url = got.out, !StudyRules.allows(url: url, sites: sites) {
                // Close it only if it still shows the same address: the user may have switched tabs since.
                let quoted = url.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                let done = Self.osascript("tell application id \"\(id)\"\nif URL of \(tab) is \"\(quoted)\" then\nclose \(tab)\nreturn \"closed\"\nend if\nend tell")
                if done.out == "closed" { closed = URL(string: url)?.host ?? url }
            }
            DispatchQueue.main.async {
                self.checking = false
                if let closed { self.notify("Closed \(closed). Only study sites can be open during a session.") }
                if got.err.contains("-1743"), !self.warnedPermission { // macOS: not allowed to control the browser
                    self.warnedPermission = true
                    self.onBlock("Sites are not checked yet. Allow CyberPath to control \(name) in System Settings > Privacy & Security > Automation.")
                }
            }
        }
    }

    private static func osascript(_ source: String) -> (out: String?, err: String) {
        let p = Process(), out = Pipe(), err = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", source]
        p.standardOutput = out
        p.standardError = err
        guard (try? p.run()) != nil else { return (nil, "") }
        let o = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let e = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return (p.terminationStatus == 0 ? o.trimmingCharacters(in: .whitespacesAndNewlines) : nil, e)
    }
}
