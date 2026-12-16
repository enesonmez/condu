// Sums typed into Search ("12*7+3", "200*15%"), worked out (pure). The same
// rules as the source project's: a bare number or a date is no sum.

import Foundation

public enum Calc {
    /// The answer to `text` when it is a sum; nil for words, a bare number
    /// or a sum without an answer (1/0).
    public static func eval(_ text: String) -> Double? {
        if isDate(text) { return nil }
        var s = Sum(chars: Array(text).map { $0 == "−" ? "-" : $0 })
        guard let v = s.expr() else { return nil }
        s.skipSpaces()
        return s.at == s.chars.count && s.worked && v.isFinite ? v : nil
    }

    /// "2024-12-12", "12/12/2024": a file is looked for, not a sum.
    static func isDate(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespaces)
        for sep in ["-", "/", "."] {
            let parts = text.components(separatedBy: sep)
            guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { continue }
            func year(_ p: String) -> Bool { p.count == 2 || p.count == 4 }
            func dayMonth(_ x: String, _ y: String) -> Bool {
                guard x.count <= 2, y.count <= 2, let a = Int(x), let b = Int(y) else { return false }
                return (1...12).contains(min(a, b)) && max(a, b) <= 31
            }
            if (year(parts[0]) && dayMonth(parts[1], parts[2])) || (year(parts[2]) && dayMonth(parts[0], parts[1])) { return true }
        }
        return false
    }

    /// The answer as written in the result row: no needless zeros.
    public static func shown(_ v: Double) -> String {
        if v != 0, abs(v) < 1e-10 {
            // "1e-12", as it can be typed back in.
            var t = String(format: "%e", v)
            if let e = t.firstIndex(of: "e") {
                var mantissa = String(t[..<e])
                var exponent = String(t[t.index(after: e)...])
                while mantissa.contains("."), mantissa.hasSuffix("0") { mantissa.removeLast() }
                if mantissa.hasSuffix(".") { mantissa.removeLast() }
                let negative = exponent.hasPrefix("-")
                exponent = String(exponent.drop(while: { $0 == "-" || $0 == "+" || $0 == "0" }))
                t = "\(mantissa)e\(negative ? "-" : "")\(exponent)"
            }
            return t
        }
        var text = String(format: "%.10f", v)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text == "-0" ? "0" : text
    }

    /// Reads a sum from left to right; each level binds tighter than the last.
    struct Sum {
        var chars: [Character]
        var at = 0
        var depth = 0
        /// There was something to work out: a bare number is no sum.
        var worked = false

        mutating func skipSpaces() {
            while at < chars.count, chars[at] == " " { at += 1 }
        }

        mutating func peek() -> Character? {
            skipSpaces()
            return at < chars.count ? chars[at] : nil
        }

        /// Nested sums use the stack: no deeper than this.
        mutating func nested(_ read: (inout Sum) -> Double?) -> Double? {
            guard depth < 32 else { return nil }
            depth += 1
            defer { depth -= 1 }
            return read(&self)
        }

        mutating func expr() -> Double? {
            guard var v = term() else { return nil }
            while let c = peek(), c == "+" || c == "-" {
                at += 1
                guard let r = term() else { return nil }
                v = c == "+" ? v + r : v - r
                worked = true
            }
            return v.isFinite ? v : nil
        }

        mutating func term() -> Double? {
            guard var v = unary() else { return nil }
            while let c = peek(), "*/x×÷".contains(c) {
                // "x" is "times" only between two numbers.
                if c == "x", !(at + 1 < chars.count && (chars[at + 1].isNumber || " (.-".contains(chars[at + 1]))) { return nil }
                at += 1
                guard let r = unary() else { return nil }
                if c == "/" || c == "÷" {
                    guard r != 0 else { return nil }
                    v /= r
                } else {
                    v *= r
                }
                worked = true
            }
            return v.isFinite ? v : nil
        }

        /// A sign binds looser than a power: -2^2 is -4.
        mutating func unary() -> Double? {
            guard let c = peek() else { return nil }
            if c == "-" || c == "+" {
                at += 1
                guard let v = nested({ $0.unary() }) else { return nil }
                return c == "-" ? -v : v
            }
            return power()
        }

        mutating func power() -> Double? {
            guard let base = postfix() else { return nil }
            guard peek() == "^" else { return base }
            at += 1
            // From the right: 2^3^2 is 2^9. The exponent may have a sign.
            guard let e = nested({ $0.unary() }) else { return nil }
            worked = true
            let v = pow(base, e)
            return v.isFinite ? v : nil
        }

        mutating func postfix() -> Double? {
            guard var v = atom() else { return nil }
            while peek() == "%" {
                at += 1
                v /= 100
                worked = true
            }
            return v
        }

        mutating func atom() -> Double? {
            guard let c = peek() else { return nil }
            if c == "(" {
                at += 1
                guard let v = nested({ $0.expr() }), peek() == ")" else { return nil }
                at += 1
                return v
            }
            return number()
        }

        mutating func number() -> Double? {
            let start = at
            var digits = 0
            while at < chars.count, chars[at].isASCII, chars[at].isNumber { at += 1; digits += 1 }
            if at < chars.count, chars[at] == "." {
                at += 1
                while at < chars.count, chars[at].isASCII, chars[at].isNumber { at += 1; digits += 1 }
            }
            guard digits > 0 else { return nil }
            // "2.5e-3", but not the "e" of a word.
            if at < chars.count, chars[at] == "e" || chars[at] == "E" {
                var j = at + 1
                if j < chars.count, chars[j] == "+" || chars[j] == "-" { j += 1 }
                let expStart = j
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1 }
                if j > expStart { at = j }
            }
            guard let v = Double(String(chars[start..<at])), v.isFinite else { return nil }
            return v
        }
    }
}
