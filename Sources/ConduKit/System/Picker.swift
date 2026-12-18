// macOS' own window for picking files or a folder, for the Tools tab. What
// the user picks there is their yes to those files: the converter reads
// them, and puts its result beside them or into the folder they chose.
//
// Tests get a `ScriptedPicker`, which shows no window and "picks" what the
// test said.

import AppKit
import UniformTypeIdentifiers

public protocol FilePicker: AnyObject {
    /// Shows macOS' window for picking files with one of `endings` (lowercase,
    /// no dot). `done` is called on the main thread with what was picked,
    /// empty when the user left the window. Call it on the main thread.
    func chooseFiles(endings: [String], _ done: @escaping ([URL]) -> Void)
    /// The same for one folder (the user may make a new one in the window); nil when they left it.
    func chooseFolder(_ done: @escaping (URL?) -> Void)
}

public final class MacPicker: FilePicker {
    /// The window on view, if any: a second one isn't opened over it.
    private var open: NSOpenPanel?

    public init() {}

    private func show(_ configure: (NSOpenPanel) -> Void, _ done: @escaping ([URL]) -> Void) {
        if let open = open {
            // Asked again while it is up: bring it forward, pick nothing new.
            open.makeKeyAndOrderFront(nil)
            return
        }
        let panel = NSOpenPanel()
        panel.canCreateDirectories = false
        panel.resolvesAliases = true
        configure(panel)
        open = panel
        // Condu has no Dock icon and is rarely in front: without this the window opens behind the others.
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] answer in
            self?.open = nil
            done(answer == .OK ? panel.urls : [])
        }
    }

    public func chooseFiles(endings: [String], _ done: @escaping ([URL]) -> Void) {
        show({ panel in
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = true
            let types = endings.compactMap { UTType(filenameExtension: $0) }
            // (An ending macOS has no type for would empty the list and let nothing be picked.)
            if types.count == endings.count { panel.allowedContentTypes = types }
        }, done)
    }

    public func chooseFolder(_ done: @escaping (URL?) -> Void) {
        show({ panel in
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.canCreateDirectories = true
        }) { done($0.first) }
    }
}

/// A picker that shows nothing, for tests: it "picks" what it was told.
public final class ScriptedPicker: FilePicker {
    /// What the next question for files answers; emptied by the question.
    public var files: [URL] = []
    public var folder: URL?
    /// What was asked: "files" with the number of endings offered, or "folder".
    public private(set) var asked: [String] = []

    public init() {}

    public func chooseFiles(endings: [String], _ done: @escaping ([URL]) -> Void) {
        asked.append("files \(endings.count)")
        let picked = files
        files = []
        done(picked)
    }

    public func chooseFolder(_ done: @escaping (URL?) -> Void) {
        asked.append("folder")
        let picked = folder
        folder = nil
        done(picked)
    }
}

public extension Services {
    var picker: FilePicker { self.get("picker") { MacPicker() as FilePicker } }
}
