// Small things several tabs share: dates as the user's language writes them,
// and work that waits a moment so it is done once, not at every keystroke.

import AppKit
import ConduCore

public enum DateText {
    /// The language Condu speaks, as a region for names of days and months.
    static var locale: Locale { Locale(identifier: I18n.shared.lang.rawValue.replacingOccurrences(of: "-", with: "_")) }

    /// Whether the Mac's clock counts to twelve.
    public static var twelveHour: Bool = {
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: Locale.current)?.contains("a") ?? false
    }()

    private static var formatters: [String: DateFormatter] = [:]

    /// One for each language spoken so far and each template: making one is slow, and a draw of the Calendar asks ten times.
    /// macOS knows how a language writes a date; English keeps Condu's own order, the day before the month.
    private static func formatter(_ template: String = "", english: String = "") -> DateFormatter {
        let lang = I18n.shared.lang, key = "\(lang.rawValue) \(template)"
        if let have = formatters[key] { return have }
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = TimeZone(secondsFromGMT: 0)
        if lang == .en { f.dateFormat = english } else { f.setLocalizedDateFormatFromTemplate(template) }
        formatters[key] = f
        return f
    }

    private static func written(_ d: Day, _ template: String, english: String) -> String {
        formatter(template, english: english).string(from: Date(timeIntervalSince1970: Double(d.number) * 86400))
    }

    /// "18:00" or "6:00 PM", of minutes of local time.
    public static func time(_ minutes: Int) -> String {
        WallClock.text(minuteOfDay: WallClock.minuteOfDay(minutes), twelveHour: twelveHour)
    }

    /// `weekday`: 0 Monday … 6 Sunday.
    public static func weekdayShort(_ weekday: Int) -> String {
        let s = formatter().shortStandaloneWeekdaySymbols ?? []
        let i = (weekday + 1) % 7   // Foundation starts on Sunday
        return i < s.count ? s[i] : ""
    }

    /// For the head of a column, without the full stop some languages put after it. Never cut: in Portuguese two
    /// letters are "se" for Monday and for Friday. In Vietnamese the shortest names, "T2" to "T7": the short ones
    /// grew from "Th 2" to "Thứ 2" with a later macOS 26, too long for a column.
    static func weekdayHead(_ weekday: Int) -> String {
        if I18n.shared.lang == .vi, let s = formatter().veryShortStandaloneWeekdaySymbols, s.count == 7 { return s[(weekday + 1) % 7] }
        return weekdayShort(weekday).replacingOccurrences(of: ".", with: "")
    }

    public static func weekdayLong(_ weekday: Int) -> String {
        let s = formatter().standaloneWeekdaySymbols ?? []
        let i = (weekday + 1) % 7
        return i < s.count ? s[i] : ""
    }

    /// "16 December".
    public static func dayMonth(_ d: Day, short: Bool = false) -> String {
        short ? written(d, "dMMM", english: "d MMM") : written(d, "dMMMM", english: "d MMMM")
    }

    /// "Monday, 7 December".
    public static func weekdayDate(_ d: Day, short: Bool = false) -> String {
        short ? written(d, "EEEEdMMM", english: "EEEE, d MMM") : written(d, "EEEEdMMMM", english: "EEEE, d MMMM")
    }

    /// "December 2026".
    public static func monthYear(_ month: Int, _ year: Int, short: Bool = false) -> String {
        let d = Day(year: year, month: month, day: 1)
        return short ? written(d, "yMMM", english: "MMM y") : written(d, "yMMMM", english: "MMMM y")
    }

    /// "Today", "Tomorrow", "Yesterday", or the weekday and date.
    public static func dayName(_ d: Day, today: Day) -> String {
        switch d.number - today.number {
        case 0: return tr("Today")
        case 1: return tr("Tomorrow")
        case -1: return tr("Yesterday")
        default: return written(d, "EEEdMMM", english: "EEE d MMM")
        }
    }

    /// When something is due, short: "18:00" today, "Tomorrow 9:00", "Fri 9:00" this week, "12 Dec" later.
    public static func due(_ at: Int, now: Int) -> String {
        let day = WallClock.day(of: at), today = WallClock.day(of: now)
        switch day.number - today.number {
        case 0: return time(at)
        case 1: return "\(tr("Tomorrow")) \(time(at))"
        case -1: return "\(tr("Yesterday")) \(time(at))"
        case 2...6: return "\(weekdayShort(day.weekday)) \(time(at))"
        default: return dayMonth(day, short: true)
        }
    }

    /// The week's first day as 0 Monday … 6 Sunday. `setting`: 0 as the
    /// region says, else 1 Sunday … 7 Saturday (as macOS counts).
    public static func firstWeekday(_ setting: Int) -> Int {
        let mac = (1...7).contains(setting) ? setting : Calendar.current.firstWeekday
        return (mac + 5) % 7
    }

    public static var nowMs: Int { Int(Now.date.timeIntervalSince1970 * 1000) }
}

extension Timer {
    /// A timer that also runs while a menu is open or something is dragged, which a scheduled one doesn't.
    static func main(_ seconds: TimeInterval, repeats: Bool, tolerance: TimeInterval = 0,
                     _ work: @escaping (Timer) -> Void) -> Timer {
        let t = Timer(timeInterval: seconds, repeats: repeats, block: work)
        t.tolerance = tolerance
        RunLoop.main.add(t, forMode: .common)
        return t
    }

    /// Runs once, when the clock comes to `at` (minutes of local time since 1970); soon if that is over.
    static func when(_ at: Int, _ work: @escaping (Timer) -> Void) -> Timer {
        when(WallClock.date(minutes: at), work)
    }

    /// Runs once, at `moment`; soon if that is over.
    static func when(_ moment: Date, _ work: @escaping (Timer) -> Void) -> Timer {
        let wait = moment.timeIntervalSince(Now.date)
        return main(max(0.2, wait + 0.05), repeats: false, tolerance: wait > 120 ? 1 : 0.1, work)
    }
}

/// Does `work` once, a moment after the last call: for saving while typing.
public final class Debounce {
    private var timer: Timer?
    private var work: (() -> Void)?
    private let delay: TimeInterval

    public init(_ delay: TimeInterval = 0.4) {
        self.delay = delay
    }

    public func schedule(_ work: @escaping () -> Void) {
        self.work = work
        timer?.invalidate()
        timer = Timer.main(delay, repeats: false, tolerance: delay / 4) { [weak self] _ in self?.flush() }
    }

    /// Does what waits now.
    public func flush() {
        timer?.invalidate()
        timer = nil
        let w = work
        work = nil
        w?()
    }

    /// Forgets what waits.
    public func cancel() {
        timer?.invalidate()
        timer = nil
        work = nil
    }

    public var waiting: Bool { work != nil }
}

public extension Painter {
    /// Text with a line through it (a task that is done).
    func struck(_ s: String, in r: Rect, size: Double = 13, color: RGBA? = nil) {
        text(s, in: r, size: size, color: color)
        let w = measure(s, size: size, width: r.w).w
        if w > 0 { line(r.x, r.midY + 0.5, r.x + w, r.midY + 0.5, color ?? subtext, width: 1) }
    }

    /// A small label with a faint background; gives back its width. Not clickable.
    @discardableResult
    func tag(_ s: String, rightEdge x: Double, midY: Double, color: RGBA? = nil) -> Double {
        let w = measure(s, size: 10.5, weight: .medium, digits: true).w + 12
        let r = Rect(x: x - w, y: midY - 9, w: w, h: 18)
        let ink = color ?? subtext
        fill(r, ink.alpha(0.14), radius: 9)
        text(s, in: r, size: 10.5, weight: .medium, color: ink, align: .centre, digits: true)
        return w
    }

    /// What a tab says when it needs the user's yes first: why, and the button for it.
    func ask(_ symbol: String, _ title: String, _ subtitle: String, button label: String, _ action: Action,
             enabled: Bool = true, in r: Rect) {
        let (foot, words) = r.cutBottom(40)
        empty(symbol, title, subtitle, in: words)
        let w = measure(label, size: 12, weight: .medium).w + 28
        button(label, in: Rect(x: r.midX - w / 2, y: foot.y + 4, w: w, h: 28), action, style: .accent, enabled: enabled)
    }

    /// A small heading above a list.
    func heading(_ s: String, in r: Rect) {
        text(s.uppercased(), in: r, size: 10, weight: .semibold, color: subtext)
    }
}
