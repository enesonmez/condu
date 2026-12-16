// Small files in the data folder, written whole or not at all. A file that
// can't be read is put aside as `.bad` rather than lost or written over.

import Foundation

public struct Kept<T: Codable> {
    public let url: URL
    public let gate: FileGate

    public init(_ name: String, gate: FileGate = .shared) {
        self.gate = gate
        self.url = gate.dataDir.appendingPathComponent(name)
    }

    /// What the file holds; `fallback` when there is none or it is broken.
    public func load(_ fallback: T) -> T {
        guard let data = try? Data(contentsOf: url) else { return fallback }
        do {
            return try Kept.decoder.decode(T.self, from: data)
        } catch {
            Log.debug("\(url.lastPathComponent) can't be read: put aside")
            let bad = url.appendingPathExtension("bad")
            try? gate.remove(bad)
            try? gate.move(url, to: bad)
            return fallback
        }
    }

    @discardableResult
    public func save(_ value: T) -> Bool {
        do {
            try gate.write(try Kept.encoder.encode(value), to: url)
            return true
        } catch {
            Log.debug("\(url.lastPathComponent) can't be written")
            return false
        }
    }

    public func delete() {
        try? gate.remove(url)
    }

    static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    static var decoder: JSONDecoder { JSONDecoder() }
}

/// Debug output to the system log's memory. Never to a file of ours, and
/// never anything of the user's: no clipboard text, titles or network names.
public enum Log {
    public static var sink: ((String) -> Void)?
    public static var verbose = ProcessInfo.processInfo.environment["CONDU_LOG"] != nil

    public static func debug(_ message: @autoclosure () -> String) {
        if let sink = sink { sink(message()) }
        if verbose { FileHandle.standardError.write(Data(("condu: " + message() + "\n").utf8)) }
    }
}
