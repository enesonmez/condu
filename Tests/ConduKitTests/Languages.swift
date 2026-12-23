// Every text in every language. Whatever the other tests bring up is looked at
// here as well, without a line in them: each text asked for with `tr` has its
// line in every language file (`listen`). A text no test brings up is not seen
// here; `scripts/check-lang.py` sees those written at the call itself.

import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

enum Languages {
    /// All but English, with their lines.
    static let all: [(lang: Lang, lines: [String: String])] = Lang.allCases.filter { $0 != .en }.map { lang in
        let file = AppResources.url("lang")!.appendingPathComponent("\(lang.rawValue).txt")
        return (lang, I18n.parse((try? String(contentsOf: file, encoding: .utf8)) ?? ""))
    }

    /// Names, the same in every language.
    private static let names = Set(["", "config.toml", "Siri", "Time Machine"] + AILinks.all.map(\.name) + Lang.allCases.map(\.nativeName))
    private static let lock = NSLock()
    private static var told = Set<String>()

    static func listen() {
        guard I18n.asked == nil else { return }
        I18n.asked = { key, _ in
            lock.lock()
            defer { lock.unlock() }
            guard !names.contains(key), told.insert(key).inserted else { return }
            let without = all.filter { $0.lines[key] == nil }.map(\.lang.rawValue)
            if !without.isEmpty { Issue.record("no line for \"\(key)\" in \(without.joined(separator: ", "))") }
        }
    }
}

@Suite struct LanguageTests {
    /// Condu reads the time of a reminder as digits or in English, whatever language it speaks.
    @Test func theExampleOfAReminderIsOneInEveryLanguage() throws {
        let morning = TestClock.monday.number * 1440 + 9 * 60
        for (lang, lines) in Languages.all {
            let example = try #require(lines["call mum 6pm"])
            guard case .success(let it) = ReminderWords.read(example, picked: TestClock.monday, now: morning) else {
                Issue.record("\(lang.rawValue): \(example)")
                continue
            }
            #expect(it.at == TestClock.monday.number * 1440 + 18 * 60, "\(lang.rawValue): \(example)")
        }
    }
}
