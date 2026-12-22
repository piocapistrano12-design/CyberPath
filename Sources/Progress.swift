import Foundation

/// Ticked tasks, focus time and quiz results as text, to move between devices. Same format as windows/src/logic.js.
struct Progress: Codable, Equatable {
    var app = "CyberPath"
    var doneTasks: [String] = []
    var focus: [String: Double] = [:]
    var bestQuizScore = 0
    var missedQuestions: [String] = []

    /// Joins progress from another device into this one's. Nothing is lost: ticked tasks add up, the higher number wins.
    /// Returns nil when the text is not a CyberPath export.
    func merged(with text: String, tasks: [String], questions: [String]) -> Progress? {
        guard let p = try? JSONDecoder().decode(Progress.self, from: Data(text.utf8)), p.app == "CyberPath" else { return nil }
        func join(_ a: [String], _ b: [String], _ valid: [String]) -> [String] { a + b.filter { valid.contains($0) && !a.contains($0) } }
        var out = self
        out.doneTasks = join(doneTasks, p.doneTasks, tasks)
        out.missedQuestions = join(missedQuestions, p.missedQuestions, questions)
        for (day, s) in p.focus where day.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil && (0...86400).contains(s) {
            out.focus[day] = max(out.focus[day] ?? 0, s)
        }
        if (0...Quiz.round).contains(p.bestQuizScore) { out.bestQuizScore = max(bestQuizScore, p.bestQuizScore) }
        return out
    }

    static var current: Progress {
        let d = UserDefaults.standard
        return Progress(doneTasks: (d.string(forKey: "doneTasks") ?? "").split(separator: ",").map(String.init).sorted(), focus: Stats.all(),
                        bestQuizScore: d.integer(forKey: "bestQuizScore"), missedQuestions: Quiz.missed)
    }

    var text: String {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: (try? e.encode(self)) ?? Data(), as: UTF8.self)
    }

    /// Adds pasted progress to this Mac's. Returns false when the text is not a CyberPath export.
    static func add(_ text: String) -> Bool {
        guard let p = current.merged(with: text, tasks: Roadmap.phases.flatMap(\.tasks).map(\.id), questions: Quiz.questions.map(\.question)) else { return false }
        let d = UserDefaults.standard
        d.set(p.doneTasks.sorted().joined(separator: ","), forKey: "doneTasks")
        d.set(p.bestQuizScore, forKey: "bestQuizScore")
        Quiz.missed = p.missedQuestions
        for (day, s) in p.focus where s > d.double(forKey: "focus-" + day) { d.set(s, forKey: "focus-" + day) }
        return true
    }

    static func selfTest() {
        let mine = Progress(doneTasks: ["a"], focus: ["2026-12-20": 100, "2026-12-21": 50], bestQuizScore: 9, missedQuestions: ["q1"])
        let other = #"{"app":"CyberPath","doneTasks":["b","nonsense"],"focus":{"2026-12-20":40,"2026-12-21":70,"2026-12-22":1e9,"x":5},"bestQuizScore":12,"missedQuestions":["q2"]}"#
        precondition(mine.merged(with: other, tasks: ["a", "b"], questions: ["q1", "q2"])
            == Progress(doneTasks: ["a", "b"], focus: ["2026-12-20": 100, "2026-12-21": 70], bestQuizScore: 12, missedQuestions: ["q1", "q2"]))
        precondition(mine.merged(with: mine.text, tasks: ["a"], questions: ["q1"]) == mine, "a round trip changes nothing")
        for bad in ["", "hello", "{}", "null", #"{"app":"Other"}"#] { precondition(mine.merged(with: bad, tasks: [], questions: []) == nil) }
        print("Progress self-test passed")
    }
}

extension Quiz {
    static let round = 20 // questions in one round
    static var missed: [String] {
        get { UserDefaults.standard.stringArray(forKey: "missedQuestions") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "missedQuestions") }
    }
    static func pick(missedOnly: Bool) -> [QuizQuestion] {
        let m = missed
        return Array(questions.filter { !missedOnly || m.contains($0.question) }.shuffled().prefix(round))
    }
}
