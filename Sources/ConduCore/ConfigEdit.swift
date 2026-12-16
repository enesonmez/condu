// Changes single keys in config.toml text, keeping everything else (the
// user's comments, order and own themes) exactly as it was.

import Foundation

public enum ConfigEdit {
    /// `text` with `key = value` set inside `[table]` ("" = top level).
    /// `value` is already TOML (`true`, `250`, `"glass"`, `["a"]`).
    public static func set(_ text: String, table: String, key: String, value: String) -> String {
        let nl = text.contains("\r\n") ? "\r\n" : "\n"
        var lines = splitLines(text)
        let entry = "\(key) = \(value)"

        // The table's line range: after its header up to the next header.
        var start: Int?
        if table.isEmpty {
            start = 0
        } else if let header = lines.firstIndex(where: { headerName($0) == table }) {
            start = header + 1
        }
        guard let start = start else {
            var out = text
            if !out.isEmpty, !out.hasSuffix("\n") { out += nl }
            if !out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { out += nl }
            return out + "[\(table)]\(nl)\(entry)\(nl)"
        }

        var end = start
        var found: Int?
        while end < lines.count, !isHeader(lines[end]) {
            if let k = keyOf(lines[end]) {
                if k == key { found = end; break }
                end = valueEnd(lines, end)
            }
            end += 1
        }
        if let i = found {
            let last = valueEnd(lines, i)
            let indent = String(lines[i].prefix(while: { $0 == " " || $0 == "\t" }))
            // What the user wrote after the value stays ("# dark, please"), with its spacing.
            let lastLine = lines[last]
            let code = TOML.stripComment(lastLine)
            var tail = ""
            if code.count < lastLine.count {
                let spaces = code.reversed().prefix(while: { $0 == " " || $0 == "\t" }).count
                tail = String(lastLine.dropFirst(code.count - spaces))
            }
            lines.replaceSubrange(i...last, with: [indent + entry + tail])
        } else {
            // After the table's last line that says something (top level: before the first table).
            var at = end
            if !table.isEmpty {
                at = start
                for i in stride(from: end - 1, through: start, by: -1)
                where !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                    at = i + 1
                    break
                }
            }
            lines.insert(entry, at: at)
        }
        return lines.joined(separator: nl) + nl
    }

    /// `text` without `key` in `[table]`; unchanged when it isn't there.
    public static func remove(_ text: String, table: String, key: String) -> String {
        let nl = text.contains("\r\n") ? "\r\n" : "\n"
        var lines = splitLines(text)
        var i = 0
        if !table.isEmpty {
            guard let header = lines.firstIndex(where: { headerName($0) == table }) else { return text }
            i = header + 1
        }
        while i < lines.count, !isHeader(lines[i]) {
            if let k = keyOf(lines[i]) {
                let last = valueEnd(lines, i)
                if k == key {
                    lines.removeSubrange(i...last)
                    return lines.joined(separator: nl) + (lines.isEmpty ? "" : nl)
                }
                i = last
            }
            i += 1
        }
        return text
    }

    // MARK: TOML literals

    public static func literal(_ s: String) -> String {
        var out = "\""
        for c in s {
            switch c {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case "\r": out += "\\r"
            default: out.append(c)
            }
        }
        return out + "\""
    }

    public static func literal(_ b: Bool) -> String { b ? "true" : "false" }

    public static func literal(_ list: [String]) -> String {
        "[" + list.map { literal($0) }.joined(separator: ", ") + "]"
    }

    public static func literal(_ d: Double) -> String {
        d == d.rounded() && abs(d) < 1e15 ? String(Int64(d)) : String(d)
    }

    // MARK: Lines

    static func splitLines(_ text: String) -> [String] {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        return lines
    }

    static func isHeader(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("[") && line.contains("]")
    }

    /// The table a `[name]` line opens; nil for `[[lists]]` and other lines.
    static func headerName(_ line: String) -> String? {
        let head = TOML.stripComment(line).trimmingCharacters(in: .whitespaces)
        guard head.hasPrefix("["), head.hasSuffix("]"), !head.hasPrefix("[[") else { return nil }
        return unquoted(String(head.dropFirst().dropLast()))
    }

    // Settings writes simple names, which TOML also allows in quotes.
    static func unquoted(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        for q in ["\"", "'"] where t.count >= 2 && t.hasPrefix(q) && t.hasSuffix(q) {
            return String(t.dropFirst().dropLast())
        }
        return t
    }

    /// The key a `key = value` line sets, if it is one.
    static func keyOf(_ line: String) -> String? {
        let t = line.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("#") || t.hasPrefix("[") { return nil }
        guard let eq = TOML.indexOfEquals(t) else { return nil }
        return unquoted(String(t[..<eq]))
    }

    /// The last line of the value starting on line `i` (lists over several lines).
    static func valueEnd(_ lines: [String], _ i: Int) -> Int {
        var joined = ""
        for j in i..<lines.count {
            var part = TOML.stripComment(lines[j])
            if j == i, let eq = TOML.indexOfEquals(part) { part = String(part[part.index(after: eq)...]) }
            joined += part + " "
            if TOML.balanced(joined) { return j }
        }
        return i
    }
}
