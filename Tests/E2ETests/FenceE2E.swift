// The write fence: the built app goes through all its tabs under macOS' own
// `sandbox-exec`, with a profile that lets it write only where it may. It is
// killed at the first write outside, so none goes unseen, also one whose
// failure the app would have swallowed. (The system's log is no such witness:
// it leaves out some refusals. But look there first for which file it was:
//   /usr/bin/log show --last 5m --predicate 'eventMessage CONTAINS "Sandbox: Condu("'
// Nothing there: something only asked `access(…, W_OK)`, which counts as a write here.)

import AppKit
import ConduCore
import Foundation
import Testing

@Suite(.serialized) struct FenceE2E {
    static let tool = "/usr/bin/sandbox-exec"

    /// Whether this macOS still has the tool and lets it work (it is deprecated, and does nothing inside another sandbox).
    static let works: Bool = {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = ["-p", "(version 1)(allow default)", "/usr/bin/true"]
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }()

    /// The app may do everything but write; and write only into `folder`, its own temporary folder, and what macOS'
    /// own frameworks write inside the app's process whatever the app does.
    static func fence(around folder: URL) throws -> [String] {
        // (Not `FileGate.resolved`: it writes /private/var as /var, and the sandbox knows only the real path.)
        func real(_ path: String) throws -> String {
            guard let p = realpath(path, nil) else { throw E2EError(description: "no folder at \(path)") }
            defer { free(p) }
            return String(cString: p)
        }
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, buffer.count) > 0 else { throw E2EError(description: "no cache folder") }
        let temp = try real(NSTemporaryDirectory()), caches = try real(String(cString: buffer))
        let profile = """
        (version 1)
        (allow default)
        (deny file-write* (with send-signal SIGKILL))
        ; The test's own folder: the data folder, the socket and the folders for results.
        (allow file-write* (subpath "\(try real(folder.path))"))
        ; FileGate.defaultTempDir(): results are made there first.
        (allow file-write* (subpath "\(temp)/\(FileGate.bundleID)"))
        ; Foundation makes the new file of an atomic write here before it moves it into its place.
        (allow file-write* (literal "\(temp)/TemporaryItems") (prefix "\(temp)/TemporaryItems/NSIRD_Condu_"))
        ; Metal keeps the shaders it built for AppKit's drawing here.
        (allow file-write* (subpath "\(caches)/\(FileGate.bundleID)"))
        ; Every program tells DTrace about itself as it is loaded.
        (allow file-write* (literal "/dev/dtracehelper"))
        ; macOS asks of an app's folder whether it could be written to (Condu's own at the start, all of them as Search lists
        ; them), and the question alone counts. A folder has no data to write: making, changing or removing what is in it
        ; stays refused.
        (allow file-write-data (vnode-type DIRECTORY))
        """
        return [tool, "-p", profile]
    }

    @Test(.enabled(if: works, "sandbox-exec is missing or refuses to run: the write fence was not tried"))
    func aDayInEveryTabWritesNothingOutsideTheFence() throws {
        let app = try Condu(config: "[search]\nfiles = false\n", start: false)
        defer { app.board.releaseGlobally() }
        let files = app.root.appendingPathComponent("files")
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let picture = files.appendingPathComponent("holiday.png")
        try madeUpPNG(true).write(to: picture)
        app.launcher = try Self.fence(around: app.root)
        try app.start()

        let tabs = try app.state().strings("tabs")
        #expect(Set(tabs) == Set(PanelID.allCases.map(\.rawValue)))
        for tab in tabs {
            #expect(try app.open(tab).string("tab") == tab)
            #expect(pictureHasContent(try app.shot()), "\(tab) drew nothing")
        }
        try app.open("notes")
        try app.type(#require(try app.state().strings("fields").first { $0.hasPrefix("note.") }), "Paint for the fence")
        try app.open("todo")
        try app.type("todo.new", "buy milk", commit: true)
        try app.open("calendar")
        try app.type("cal.new", "tea in 3 hours", commit: true)
        app.copy("a made-up line")
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 1 })
        app.board.clearContents()
        app.board.setData(try madeUpPNG(false), forType: .png)
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 2 })
        try app.send("close")
        try app.send("drop", ["paths": [picture.path]])
        #expect(try app.panel("shelf")["count"] as? Int == 1)

        try app.open("tools")
        try app.send("drop", ["paths": [picture.path]])
        try app.click("tools.to:jpg")
        #expect(try app.waitPanel("tools", 20) { $0.string("state") == "done" })
        #expect(names(files) == ["holiday.jpg", "holiday.png"])
        try app.click("tools.screen")
        #expect(try app.wait { _ in names(app.data.appendingPathComponent("screenshots")).count == 1 })
        // (It is copied as well, onto the test's clipboard, and kept from there.)
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 3 })

        for page in SettingsModel.pages() {
            #expect(try app.send("settings", ["open": true, "page": page.id]).bool("visible"), "\(page.id)")
        }
        try app.send("settings", ["open": false])
        #expect(try app.send("setting", ["id": "theme", "value": "forest"]).bool("written"))
        #expect(try app.send("popup", ["title": "Stand-up"]).dict("popup").string("title") == "Stand-up")

        // What it writes as it quits counts too, both times.
        try app.restart()
        #expect(app.ending == "status 0")
        #expect(try app.panel("notes")["count"] as? Int == 1)
        #expect(try app.panel("todo")["open"] as? Int == 1)
        #expect(try app.panel("calendar")["reminders"] as? Int == 1)
        #expect(try app.panel("clipboard").dict("kinds").mapValues { $0 as? Int } == ["text": 1, "image": 2])
        #expect(try app.panel("shelf")["count"] as? Int == 1)
        #expect(try app.readConfig().contains("theme = \"forest\""))
        app.stop()
        #expect(app.ending == "status 0")
    }

    /// Without this a fence that lets everything through would pass the test above.
    @Test(.enabled(if: works, "sandbox-exec is missing or refuses to run: the write fence was not tried"))
    func aWriteOutsideTheFenceEndsTheApp() throws {
        let app = try Condu(start: false, first: true)
        let elsewhere = app.root.appendingPathComponent("elsewhere")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        // The same fence around another folder: the app's first write, its config.toml, is outside.
        app.launcher = try Self.fence(around: elsewhere)
        #expect(throws: E2EError.self) { try app.start() }
        #expect(app.ending == "signal 9")
        #expect(app.dataFiles().isEmpty)
        // And it was the fence: around the right folder it starts.
        app.launcher = try Self.fence(around: app.root)
        try app.start()
        #expect(app.dataFiles().contains("config.toml"))
    }
}
