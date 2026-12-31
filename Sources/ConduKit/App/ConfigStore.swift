// config.toml on disk: read at the start, watched for edits (the user's or
// Settings'), and changed one key at a time so comments and order stay. A file
// with a mistake that spoils all of it changes nothing and is never written over.

import Foundation
import ConduCore

public final class ConfigStore {
    public private(set) var config = Config()
    public private(set) var problems: [ConfigProblem] = []
    public private(set) var text = ""
    /// The file can't be read as it is: the settings stay as they were and nothing is written.
    public private(set) var stuck = false
    /// The last change couldn't be written: the folder takes no file, or config.toml is a link to a place that isn't Condu's.
    public private(set) var shut = false
    public let gate: FileGate
    public var onChange: (() -> Void)?

    private var folder: DispatchSourceFileSystemObject?
    private var file: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?

    public var url: URL { gate.dataDir.appendingPathComponent("config.toml") }

    public init(gate: FileGate) {
        self.gate = gate
        try? gate.makeDirectory(gate.dataDir)
        if !FileManager.default.fileExists(atPath: url.path) { try? gate.write(ConfigStore.starter, to: url) }
        reload()
        // The defaults, then; but a longer clipboard history than theirs would be cut down at the next copy.
        if stuck { config.clipboard.enabled = false }
    }

    /// What a new config.toml says: nothing is set, and how to set something.
    static let starter = """
    # Condu's settings. Every line is optional: what is not here is the default.
    # Settings (in the menu bar icon's menu) writes this file for you, and edits
    # made here take effect at once.
    #
    # theme = "petrol"        # petrol, wallpaper, glass, mono, black, graphite, light, ocean, forest, sunset, rose, violet
    #
    # [island]
    # idle = "auto"           # auto, clock, line, pill or hidden
    # expanded_w = 660

    """

    /// Reads the file again; true when there is something new to tell.
    @discardableResult
    func reload() -> Bool {
        let before = (config, text, problems)
        shut = false
        if let fresh = read() {
            let (parsed, found) = Config.parse(fresh)
            problems = found
            stuck = found.contains(where: \.wholeFile)
            if !stuck { (config, text) = (parsed, fresh) }
        } else {
            problems = [.unreadable]
            stuck = true
        }
        for p in problems { Log.debug("config: \(p)") }
        return before != (config, text, problems)
    }

    /// The file's text: empty when there is no file, nil when there is one that can't be read.
    private func read() -> String? {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            // The mark some editors put first: macOS 26 leaves it out by itself, macOS 15 doesn't.
            return text.hasPrefix("\u{feff}") ? String(text.dropFirst()) : text
        } catch CocoaError.fileReadNoSuchFile {
            return ""
        } catch {
            return nil
        }
    }

    /// Sets one key (`value` is already TOML); true when it was written. It
    /// isn't when the config would reject the value, or while `stuck`.
    @discardableResult
    public func set(table: String, key: String, value: String) -> Bool {
        // First what an editor saved a moment ago: that isn't written over unread.
        let edited = reload()
        let written = !stuck && write(table, key, value)
        if (written && reload()) || edited { onChange?() }
        return written
    }

    /// All settings go back to what Condu came with. The file as it was stays beside the new one; what it is called is
    /// the answer, nil when nothing was changed because that couldn't be kept. A file that can't be read is mended by it.
    /// What the clipboard keeps stays set: with less room the next copy would throw old ones away.
    func reset() -> String? {
        let kept = FileGate.freeName(in: gate.dataDir, base: "config before", ext: "toml"), usual = SettingsModel.values(Config()), now = SettingsModel.values(config)
        var fresh = ConfigStore.starter
        for row in SettingsModel.pages().flatMap(\.rows) where row.table == "clipboard" && now[row.id] != usual[row.id] {
            if let v = now[row.id], let e = SettingsModel.edit(row, v, config: config) { fresh = ConfigEdit.set(fresh, table: e.table, key: e.key, value: e.literal) }
        }
        do {
            try gate.copy(url, to: kept)
            try gate.write(fresh, to: url)
        } catch {
            shut = true
            return nil
        }
        if reload() { onChange?() }
        return kept.lastPathComponent
    }

    private func write(_ table: String, _ key: String, _ value: String) -> Bool {
        let next = ConfigEdit.set(text, table: table, key: key, value: value)
        let found = Config.parse(next).1
        // A file that can't be read at all counts as one problem only: it is never written, however many there were.
        guard found.count <= problems.count, !found.contains(where: \.wholeFile) else {
            Log.debug("config: \(table).\(key) not written: it would not be valid")
            return false
        }
        shut = (try? gate.write(next, to: url)) == nil
        return !shut
    }

    /// Tells `onChange` when the file is edited. Most editors write a new one and move it over the old, which only the
    /// folder tells; some write into the one that is there, which only the file does.
    public func watch() {
        folder = follow(gate.dataDir)
        file = follow(url)
    }

    private func follow(_ place: URL) -> DispatchSourceFileSystemObject? {
        let fd = Darwin.open(place.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .extend, .rename],
                                                            queue: .main)
        src.setEventHandler { [weak self] in self?.edited() }
        src.setCancelHandler { close(fd) }
        src.resume()
        return src
    }

    private func edited() {
        // Editors write in several steps: wait until they are done.
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            // Another file may stand there now.
            self.file?.cancel()
            self.file = self.follow(self.url)
            if self.reload() { self.onChange?() }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    public func stop() {
        pending?.cancel()
        folder?.cancel()
        file?.cancel()
        folder = nil
        file = nil
    }
}
