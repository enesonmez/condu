// A reader for the part of TOML that config.toml uses: tables, arrays of
// tables, strings, numbers, booleans and arrays. No dates and no inline
// tables: the settings never need them, and a parser this small stays honest.

import Foundation

public enum TOMLValue: Equatable {
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case array([TOMLValue])
    case table([String: TOMLValue])

    public var string: String? { if case .string(let s) = self { return s } else { return nil } }
    public var bool: Bool? { if case .bool(let b) = self { return b } else { return nil } }
    public var table: [String: TOMLValue]? { if case .table(let t) = self { return t } else { return nil } }
    public var array: [TOMLValue]? { if case .array(let a) = self { return a } else { return nil } }

    /// Whole numbers count as numbers with a point too: `opacity = 80` and `80.0`.
    public var number: Double? {
        switch self {
        case .int(let i): return Double(i)
        case .double(let d): return d
        default: return nil
        }
    }
}

public struct TOMLError: Error, Equatable, CustomStringConvertible {
    public let line: Int
    public let message: String
    public var description: String { "line \(line): \(message)" }
}

public enum TOML {
    public static func parse(_ text: String) throws -> [String: TOMLValue] {
        let root = Node()
        var path: [PathStep] = []
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let number = i + 1
            var line = stripComment(lines[i]).trimmingCharacters(in: .whitespaces)
            i += 1
            if line.isEmpty { continue }

            if line.hasPrefix("[[") {
                guard line.hasSuffix("]]") else { throw TOMLError(line: number, message: "expected ]]") }
                let keys = try splitKey(String(line.dropFirst(2).dropLast(2)), number)
                path = try root.openArrayTable(keys, number)
                continue
            }
            if line.hasPrefix("[") {
                guard line.hasSuffix("]") else { throw TOMLError(line: number, message: "expected ]") }
                let keys = try splitKey(String(line.dropFirst().dropLast()), number)
                path = try root.openTable(keys, number)
                continue
            }

            guard let eq = indexOfEquals(line) else {
                throw TOMLError(line: number, message: "expected key = value")
            }
            let keys = try splitKey(String(line[..<eq]), number)
            line = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            // An array may go on over several lines.
            while !balanced(line), i < lines.count {
                line += " " + stripComment(lines[i]).trimmingCharacters(in: .whitespaces)
                i += 1
            }
            var scanner = Scanner(Array(line), number)
            let value = try scanner.value()
            scanner.skipSpace()
            guard scanner.atEnd else { throw TOMLError(line: number, message: "unexpected text after the value") }
            try root.set(path, keys, value, number)
        }
        return root.plain()
    }

    // MARK: Lines

    /// The line without a `#` comment that is not inside a string.
    static func stripComment(_ line: String) -> String {
        var quote: Character?
        var escaped = false
        for (offset, c) in line.enumerated() {
            if let q = quote {
                if escaped { escaped = false } else if c == "\\" && q == "\"" { escaped = true } else if c == q { quote = nil }
            } else if c == "\"" || c == "'" {
                quote = c
            } else if c == "#" {
                return String(line.prefix(offset))
            }
        }
        return line
    }

    static func indexOfEquals(_ line: String) -> String.Index? {
        var quote: Character?
        for i in line.indices {
            let c = line[i]
            if let q = quote { if c == q { quote = nil } } else if c == "\"" || c == "'" { quote = c } else if c == "=" { return i }
        }
        return nil
    }

    /// Whether every `[` outside a string has its `]`.
    static func balanced(_ text: String) -> Bool {
        var depth = 0
        var quote: Character?
        var escaped = false
        for c in text {
            if let q = quote {
                if escaped { escaped = false } else if c == "\\" && q == "\"" { escaped = true } else if c == q { quote = nil }
            } else if c == "\"" || c == "'" {
                quote = c
            } else if c == "[" {
                depth += 1
            } else if c == "]" {
                depth -= 1
            }
        }
        return depth <= 0
    }

    static func splitKey(_ raw: String, _ number: Int) throws -> [String] {
        var parts: [String] = []
        var current = ""
        var quote: Character?
        for c in raw {
            if let q = quote {
                if c == q { quote = nil } else { current.append(c) }
            } else if c == "\"" || c == "'" {
                quote = c
            } else if c == "." {
                parts.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(c)
            }
        }
        parts.append(current.trimmingCharacters(in: .whitespaces))
        guard !parts.contains(where: { $0.isEmpty }) else { throw TOMLError(line: number, message: "empty key") }
        return parts
    }
}

// MARK: - Values

private struct Scanner {
    let chars: [Character]
    let line: Int
    var pos = 0
    var depth = 0

    init(_ chars: [Character], _ line: Int) {
        self.chars = chars
        self.line = line
    }

    var atEnd: Bool { pos >= chars.count }

    mutating func skipSpace() {
        while pos < chars.count, chars[pos] == " " || chars[pos] == "\t" { pos += 1 }
    }

    func fail(_ message: String) -> TOMLError { TOMLError(line: line, message: message) }

    mutating func value() throws -> TOMLValue {
        skipSpace()
        guard pos < chars.count else { throw fail("missing value") }
        switch chars[pos] {
        case "\"": return .string(try basicString())
        case "'": return .string(try literalString())
        case "[": return .array(try array())
        default: return try bare()
        }
    }

    mutating func basicString() throws -> String {
        pos += 1
        var out = ""
        while pos < chars.count {
            let c = chars[pos]
            pos += 1
            if c == "\"" { return out }
            guard c == "\\" else { out.append(c); continue }
            guard pos < chars.count else { break }
            let e = chars[pos]
            pos += 1
            switch e {
            case "n": out.append("\n")
            case "t": out.append("\t")
            case "r": out.append("\r")
            case "\"": out.append("\"")
            case "\\": out.append("\\")
            case "u", "U":
                let count = e == "u" ? 4 : 8
                guard pos + count <= chars.count, let code = UInt32(String(chars[pos..<pos + count]), radix: 16),
                      let scalar = Unicode.Scalar(code) else { throw fail("bad \\u escape") }
                out.unicodeScalars.append(scalar)
                pos += count
            default: throw fail("unknown escape \\\(e)")
            }
        }
        throw fail("string without an end")
    }

    mutating func literalString() throws -> String {
        pos += 1
        var out = ""
        while pos < chars.count {
            let c = chars[pos]
            pos += 1
            if c == "'" { return out }
            out.append(c)
        }
        throw fail("string without an end")
    }

    mutating func array() throws -> [TOMLValue] {
        // A list in a list in a list… would otherwise go on until the stack is full.
        guard depth < 32 else { throw fail("lists nested too deep") }
        depth += 1
        defer { depth -= 1 }
        pos += 1
        var out: [TOMLValue] = []
        while true {
            skipSpace()
            guard pos < chars.count else { throw fail("list without an end") }
            if chars[pos] == "]" { pos += 1; return out }
            out.append(try value())
            skipSpace()
            guard pos < chars.count else { throw fail("list without an end") }
            if chars[pos] == "," { pos += 1 } else if chars[pos] != "]" { throw fail("expected , or ] in a list") }
        }
    }

    mutating func bare() throws -> TOMLValue {
        let start = pos
        while pos < chars.count, !",] \t".contains(chars[pos]) { pos += 1 }
        let word = String(chars[start..<pos])
        if word == "true" { return .bool(true) }
        if word == "false" { return .bool(false) }
        let digits = word.replacingOccurrences(of: "_", with: "")
        if let i = Int64(digits) { return .int(i) }
        if let d = Double(digits), d.isFinite { return .double(d) }
        throw fail("\(word) is not a value: text needs quotes")
    }
}

// MARK: - The tree while it is built

private enum PathStep {
    case key(String)
    /// The last table of the list under this key.
    case last(String)
}

private final class Node {
    var values: [String: TOMLValue] = [:]
    var tables: [String: Node] = [:]
    var lists: [String: [Node]] = [:]

    func child(_ step: PathStep) -> Node? {
        switch step {
        case .key(let k): return tables[k]
        case .last(let k): return lists[k]?.last
        }
    }

    func walk(_ path: [PathStep]) -> Node? {
        var node: Node = self
        for step in path {
            guard let next = node.child(step) else { return nil }
            node = next
        }
        return node
    }

    /// The table at `keys`, made on the way; through a list, its last table.
    func descend(_ keys: [String], _ number: Int) throws -> (Node, [PathStep]) {
        var node: Node = self
        var path: [PathStep] = []
        for k in keys {
            if let list = node.lists[k], let last = list.last {
                node = last
                path.append(.last(k))
            } else {
                guard node.values[k] == nil else { throw TOMLError(line: number, message: "\(k) is already a value") }
                if node.tables[k] == nil { node.tables[k] = Node() }
                node = node.tables[k]!
                path.append(.key(k))
            }
        }
        return (node, path)
    }

    func openTable(_ keys: [String], _ number: Int) throws -> [PathStep] {
        try descend(keys, number).1
    }

    func openArrayTable(_ keys: [String], _ number: Int) throws -> [PathStep] {
        let (parent, parentPath) = try descend(Array(keys.dropLast()), number)
        let k = keys[keys.count - 1]
        guard parent.values[k] == nil, parent.tables[k] == nil else {
            throw TOMLError(line: number, message: "\(k) is not a list of tables")
        }
        parent.lists[k, default: []].append(Node())
        return parentPath + [.last(k)]
    }

    func set(_ path: [PathStep], _ keys: [String], _ value: TOMLValue, _ number: Int) throws {
        guard let base = walk(path) else { throw TOMLError(line: number, message: "lost table") }
        let (node, _) = try base.descend(Array(keys.dropLast()), number)
        let k = keys[keys.count - 1]
        guard node.values[k] == nil, node.tables[k] == nil, node.lists[k] == nil else {
            throw TOMLError(line: number, message: "\(k) is set twice")
        }
        node.values[k] = value
    }

    func plain() -> [String: TOMLValue] {
        var out = values
        for (k, t) in tables { out[k] = .table(t.plain()) }
        for (k, l) in lists { out[k] = .array(l.map { .table($0.plain()) }) }
        return out
    }
}
