// The Tools tab in the real app. In `--e2e` mode the screen and macOS' file
// window are scripted stand-ins: no picture of the real screen is taken and
// no window opens. The converter is the real one: the test converts small
// pictures it draws itself, in its own folder. No program is ever started
// (the runner is scripted too, and the last test asks it what it was asked).

import AppKit
import Foundation
import ImageIO
import Testing

/// A small made-up picture as PNG: two coloured halves.
func madeUpPNG(_ red: Bool) throws -> Data {
    let w = 64, h = 40
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw E2EError(description: "no context") }
    ctx.setFillColor(red: red ? 0.9 : 0.2, green: 0.4, blue: red ? 0.2 : 0.9, alpha: 1)
    ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
    ctx.setFillColor(red: 0.95, green: 0.85, blue: 0.2, alpha: 1)
    ctx.fill(CGRect(x: w / 2, y: 0, width: w / 2, height: h))
    let data = NSMutableData()
    guard let image = ctx.makeImage(), let out = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else {
        throw E2EError(description: "no picture")
    }
    CGImageDestinationAddImage(out, image, nil)
    guard CGImageDestinationFinalize(out) else { throw E2EError(description: "no PNG") }
    return data as Data
}

func names(_ folder: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
}

@Suite(.serialized) struct ToolsE2E {
    static let screenRecording = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"

    @Test func aScreenshotByTheButtonAndByTheKeyLandsInTheTestsOwnFolder() throws {
        let app = try Condu()
        let shots = app.data.appendingPathComponent("screenshots")
        try app.open("tools")
        #expect(try app.panel("tools")["shots"] as? Int == 0)
        try app.click("tools.screen")
        #expect(try app.wait { _ in names(shots).count == 1 })
        #expect(try app.wait { $0.dict("popup").string("title") == "Screenshot taken" })
        #expect(try app.state().bool("open") == false && app.state().bool("visible"), "the island is back, closed")
        // The key does the same, with macOS' picker.
        try app.send("service", ["hotkey": "screenshot"])
        #expect(try app.wait { _ in names(shots).count == 2 })
        let said = try app.send("service", ["screen": [:] as [String: Any]])
        #expect(said["questions"] as? Int == 0, "with the permission there, macOS is asked nothing")
        let captures = said.strings("captures")
        #expect(captures.count == 2 && captures[0].hasPrefix("screen ") && captures[1] == "area")
        #expect(names(shots).allSatisfy { $0.hasPrefix("Screenshot ") && $0.hasSuffix(".png") })
        // Opened again, the tab shows them.
        try app.open("tools")
        #expect(try app.waitPanel("tools") { $0["shots"] as? Int == 2 })
        #expect(pictureHasContent(try app.shot()))
        try app.click("tools.shot:0")
        #expect(try app.opened().first?.hasSuffix(".png") == true)
    }

    @Test func withoutThePermissionMacOSIsAskedOnceAndNoPictureIsTaken() throws {
        let app = try Condu()
        let shots = app.data.appendingPathComponent("screenshots")
        try app.send("service", ["screen": ["permissionNow": "unasked", "answer": "refused"]])
        try app.open("tools")
        var said = try app.send("service", ["screen": [:] as [String: Any]])
        #expect(said["questions"] as? Int == 0, "opening the tab asks nothing")
        try app.click("tools.area")
        said = try app.send("service", ["screen": [:] as [String: Any]])
        #expect(said["questions"] as? Int == 1 && said.strings("captures").isEmpty)
        #expect(try app.panel("tools").bool("note"))
        #expect(pictureHasContent(try app.shot()))
        try app.click("tools.allow")
        #expect(try app.opened() == [Self.screenRecording])
        // By the key with the island closed: it opens on the tab, so the note is seen.
        try app.send("close")
        try app.send("service", ["hotkey": "screenshot"])
        let s = try app.state()
        #expect(s.bool("open") && s.string("tab") == "tools")
        said = try app.send("service", ["screen": [:] as [String: Any]])
        #expect(said["questions"] as? Int == 2 && said.strings("captures").isEmpty)
        #expect(!FileManager.default.fileExists(atPath: shots.path))
    }

    @Test func aScanOfThreePagesKeepsThemAll() throws {
        let app = try Condu()
        let dir = app.root.appendingPathComponent("files"), scan = dir.appendingPathComponent("scan.tiff")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let page = try #require(CGImageSourceCreateWithData(try madeUpPNG(true) as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        let pages = try #require(CGImageDestinationCreateWithURL(scan as CFURL, "public.tiff" as CFString, 3, nil))
        for _ in 0..<3 { CGImageDestinationAddImage(pages, page, nil) }
        #expect(CGImageDestinationFinalize(pages))
        try app.open("tools")
        try app.send("drop", ["paths": [scan.path]])
        try app.click("tools.to:png")
        #expect(try app.waitPanel("tools") { $0.strings("madeNames") == ["scan"] })
        #expect(names(dir.appendingPathComponent("scan")) == ["scan 01.png", "scan 02.png", "scan 03.png"])
    }

    @Test func realPicturesAreConvertedBesideTheirOriginalAndNothingIsOverwritten() throws {
        let app = try Condu()
        let dir = app.root.appendingPathComponent("files")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let holiday = dir.appendingPathComponent("holiday.png"), harbour = dir.appendingPathComponent("harbour.png")
        let original = try madeUpPNG(true)
        try original.write(to: holiday)
        try madeUpPNG(false).write(to: harbour)

        // As from Finder: the island closed when the pointer went to get the file.
        try app.open("tools")
        try app.send("close")
        #expect(try app.send("drop", ["paths": [holiday.path]]).string("tab") == "tools")
        var t = try app.panel("tools")
        #expect(t.string("state") == "ready" && t.strings("offers").contains("JPG"))
        try app.click("tools.to:jpg")
        #expect(try app.waitPanel("tools") { $0.string("state") == "done" })
        #expect(try app.panel("tools").strings("madeNames") == ["holiday.jpg"])
        let jpg = dir.appendingPathComponent("holiday.jpg")
        let first = try Data(contentsOf: jpg)
        #expect(first.prefix(2) == Data([0xFF, 0xD8]), "a real JPEG")
        #expect(try Data(contentsOf: holiday) == original, "the original is only read")
        #expect(pictureHasContent(try app.shot()))

        // Again: a name of its own, and the first one stays as it was.
        try app.send("drop", ["paths": [holiday.path]])
        try app.click("tools.to:jpg")
        #expect(try app.waitPanel("tools") { $0.strings("madeNames") == ["holiday 2.jpg"] })
        #expect(try Data(contentsOf: jpg) == first)

        // Two pictures into one PDF, named after the first.
        try app.send("drop", ["paths": [holiday.path, harbour.path]])
        t = try app.panel("tools")
        #expect(t["files"] as? Int == 2)
        try app.click("tools.to:pdf")
        #expect(try app.waitPanel("tools") { $0.strings("madeNames") == ["holiday.pdf"] })
        #expect(try Data(contentsOf: dir.appendingPathComponent("holiday.pdf")).prefix(4) == Data("%PDF".utf8))
        #expect(names(dir) == ["harbour.png", "holiday 2.jpg", "holiday.jpg", "holiday.pdf", "holiday.png"])
        try app.click("tools.show")
        #expect(try app.opened() == ["reveal " + dir.appendingPathComponent("holiday.pdf").path])

        // Behind another tab the same picture goes to the File shelf.
        try app.open("notes")
        try app.send("close")
        #expect(try app.send("drop", ["paths": [holiday.path]]).string("tab") == "shelf")
    }

    @Test func aFolderThatCantBeWrittenToLeadsToOneTheUserChooses() throws {
        let app = try Condu()
        let locked = app.root.appendingPathComponent("locked"), out = app.root.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let photo = locked.appendingPathComponent("photo.png")
        try madeUpPNG(true).write(to: photo)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }

        try app.open("tools")
        try app.send("drop", ["paths": [photo.path]])
        try app.click("tools.to:jpg")
        #expect(try app.waitPanel("tools") { $0.bool("needsFolder") })
        #expect(try app.panel("tools").string("state") == "ready")
        try app.send("service", ["picker": ["folder": out.path]])
        try app.click("tools.where")
        #expect(try app.send("service", ["picker": [:] as [String: Any]]).strings("asked") == ["folder"])
        try app.click("tools.to:jpg")
        #expect(try app.waitPanel("tools") { $0.strings("madeNames") == ["photo.jpg"] })
        #expect(names(out) == ["photo.jpg"])
        #expect(names(locked) == ["photo.png"])
        // Files chosen in macOS' window are taken the same way.
        try app.send("service", ["picker": ["files": [photo.path]]])
        try app.click("tools.choose")
        #expect(try app.waitPanel("tools") { $0.string("state") == "ready" && $0["folderChosen"] as? Bool == false })
    }

    @Test func theFolderForScreenshotsIsPickedInSettings() throws {
        let app = try Condu()
        let out = app.root.appendingPathComponent("My shots")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        // One that nothing may be put into is refused, and said.
        try app.send("service", ["picker": ["folder": "/System/Library"]])
        try app.send("settings", ["page": "tools", "folder": "screenshots.folder"])
        #expect(try app.wait { $0.dict("popup").string("title") == "That folder can't be written to" })
        try app.send("service", ["picker": ["folder": out.path]])
        try app.send("settings", ["page": "tools", "folder": "screenshots.folder"])
        try app.send("settings", ["open": false])
        try app.open("tools")
        try app.click("tools.screen")
        #expect(try app.wait { _ in names(out).count == 1 })
        #expect(names(app.data.appendingPathComponent("screenshots")).isEmpty)
    }

    @Test func noProgramIsEverStarted() throws {
        let app = try Condu()
        let dir = app.root.appendingPathComponent("files")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let picture = dir.appendingPathComponent("lighthouse.png")
        try madeUpPNG(false).write(to: picture)
        try app.open("tools")
        try app.click("tools.area")
        // Out of sight while the picture is taken.
        #expect(try app.wait { $0.bool("visible") })
        try app.open("tools")
        try app.send("drop", ["paths": [picture.path]])
        try app.click("tools.to:heic")
        // (macOS' HEIC encoder takes its time when the Mac is busy with something else.)
        #expect(try app.waitPanel("tools", 40) { $0.string("state") == "done" })
        #expect(try app.send("service", ["runner": true]).strings("ran").isEmpty)
    }
}
