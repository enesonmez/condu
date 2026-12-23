// What the app was told when it was started: a data folder of its own, the
// tests' socket, what to print. (pure)

import Foundation

/// How the app was started.
public struct LaunchOptions: Equatable {
    public var dataDir: String?
    /// The socket the end-to-end tests drive the app through. Never open otherwise.
    public var e2eSocket: String?
    /// The process of the Condu this one takes over from ("Restart Condu"): it is on its way out.
    public var replaces: Int32?
    public var openSettings = false
    public var showVersion = false
    public var showHelp = false
    public var unknown: [String] = []

    public init() {}

    public static func parse(_ args: [String]) -> LaunchOptions {
        var o = LaunchOptions()
        var i = 0
        /// What follows an option as its value; the next option is not one.
        func value() -> String? {
            guard i + 1 < args.count, !args[i + 1].hasPrefix("--") else { return nil }
            i += 1
            return args[i]
        }
        while i < args.count {
            let a = args[i]
            switch a {
            case "--data-dir":
                if let v = value() { o.dataDir = v } else { o.unknown.append(a) }
            case "--e2e":
                if let v = value() { o.e2eSocket = v } else { o.unknown.append(a) }
            case "--replaces":
                if let pid = value().flatMap({ Int32($0) }) { o.replaces = pid } else { o.unknown.append(a) }
            case "--settings": o.openSettings = true
            case "--version", "-v": o.showVersion = true
            case "--help", "-h": o.showHelp = true
            default:
                // macOS adds arguments of its own (-NSDocumentRevisionsDebugMode, -psn_…): not ours to judge.
                if !a.hasPrefix("-NS"), !a.hasPrefix("-psn"), !a.hasPrefix("-Apple") { o.unknown.append(a) } else if i + 1 < args.count, !args[i + 1].hasPrefix("-") { i += 1 }
            }
            i += 1
        }
        return o
    }

    public static var help: String {
        var lines = """
        Condu \(conduVersion)

          --data-dir <folder>   keep settings and history in this folder
          --settings            open Settings at the start
          --version             print the version
          --replaces <process>  take over from this Condu, which is quitting (Restart Condu)
        """
        #if !SHIP
        lines += "\n  --e2e <socket>        test mode: take commands from this socket (only with --data-dir)"
        #endif
        return lines
    }
}
