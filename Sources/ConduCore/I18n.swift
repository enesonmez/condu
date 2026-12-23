// Languages: the words Condu shows, in the language chosen in Settings
// (`general.language`), or the Mac's own when it is "system".
//
// The English text is the key. Every word the user sees goes through `tr`
// or `trf`, always with a string literal, so the key test can find it by
// reading the source. A translation may move `{}` within its sentence, or
// write `{0}`, `{1}` to put the values in another order.
//
// Files: `Resources/lang/<code>.txt`, UTF-8, one entry per line:
// `English text<TAB>Translated text`. Lines starting with `#` are comments.
// Text from macOS, apps, files and devices, and the product name, are not
// translated.

import Foundation

public enum Lang: String, CaseIterable {
    case en, ptBR = "pt-BR", zhCN = "zh-CN", es, fr, de, hi, ja, ko, ru, vi, tr

    /// Its name in its own language (never translated).
    public var nativeName: String {
        switch self {
        case .en: return "English"
        case .ptBR: return "Português (Brasil)"
        case .zhCN: return "简体中文"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .hi: return "हिन्दी"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .ru: return "Русский"
        case .vi: return "Tiếng Việt"
        case .tr: return "Türkçe"
        }
    }

    public static func from(code: String) -> Lang? {
        allCases.first { $0.rawValue.lowercased() == code.lowercased() }
    }

    /// The language for the Mac's own list of preferred ones ("tr-TR", "pt-BR", "zh-Hans-CN"…).
    public static func matching(_ preferred: [String]) -> Lang {
        for tag in preferred {
            let t = tag.lowercased()
            if let exact = allCases.first(where: { t == $0.rawValue.lowercased() }) { return exact }
            let primary = t.split(separator: "-").first.map(String.init) ?? t
            if primary == "zh" { if t.contains("hans") || t.hasSuffix("-cn") || t == "zh" { return .zhCN } else { continue } }
            if primary == "pt" { return .ptBR }
            if let l = allCases.first(where: { $0.rawValue.lowercased() == primary }) { return l }
        }
        return .en
    }
}

public final class I18n {
    public static let shared = I18n()

    private let lock = NSLock()
    private var table: [String: String] = [:]
    public private(set) var lang = Lang.en
    /// Told of every text that is asked for, and of what is put into it. Only the tests set it.
    public static var asked: ((String, [String]) -> Void)?

    /// One file's entries. Lines without a tab, and empty translations, are skipped.
    public static func parse(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for raw in text.split(whereSeparator: { $0 == "\n" || $0 == "\r\n" }) {
            let line = raw.hasSuffix("\r") ? raw.dropLast() : raw
            if line.hasPrefix("#") { continue }
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let key = String(line[..<tab])
            let value = String(line[line.index(after: tab)...])
            if !key.isEmpty, !value.isEmpty { out[key] = value }
        }
        return out
    }

    /// Switches to `lang`; `folder` is where the language files are.
    public func use(_ lang: Lang, folder: URL?) {
        var loaded: [String: String] = [:]
        if lang != .en, let folder = folder,
           let text = try? String(contentsOf: folder.appendingPathComponent("\(lang.rawValue).txt"), encoding: .utf8) {
            loaded = I18n.parse(text)
        }
        use(lang, entries: loaded)
    }

    public func use(_ lang: Lang, entries: [String: String]) {
        lock.lock()
        self.lang = lang
        table = entries
        lock.unlock()
    }

    public func text(_ key: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        return table[key] ?? key
    }

    /// `pattern` with each `{}` filled by the next value, and `{n}` by the n-th.
    public static func fill(_ pattern: String, _ values: [String]) -> String {
        var out = ""
        var next = 0
        var i = pattern.startIndex
        while i < pattern.endIndex {
            let c = pattern[i]
            if c == "{", let close = pattern[i...].firstIndex(of: "}") {
                let inner = pattern[pattern.index(after: i)..<close]
                if inner.isEmpty {
                    if next < values.count { out += values[next] }
                    next += 1
                    i = pattern.index(after: close)
                    continue
                }
                if let n = Int(inner), n >= 0 {
                    if n < values.count { out += values[n] }
                    i = pattern.index(after: close)
                    continue
                }
            }
            out.append(c)
            i = pattern.index(after: i)
        }
        return out
    }
}

/// The text in the current language.
public func tr(_ key: String) -> String {
    I18n.asked?(key, [])
    return I18n.shared.text(key)
}

/// The text in the current language, with its `{}` filled in.
public func trf(_ key: String, _ values: CustomStringConvertible...) -> String {
    let values = values.map(\.description)
    I18n.asked?(key, values)
    return I18n.fill(I18n.shared.text(key), values)
}
