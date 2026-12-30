// The slow work of the Tools tab's screenshot half, done off the main
// thread: taking a picture with macOS' own tool into a work folder of
// Condu's, handing it to the screenshots folder under a name nothing has
// yet, and reading the newest pictures of that folder small for the tile.
//
// The picture is never written straight into the user's folder: it is made
// in a work folder (`FileGate.workFolder`) and moved over with
// `FileGate.deliver`, which never writes over anything ("Screenshot … 2.png"
// when the name is taken). The work folder goes when the job is over,
// whatever happened. The folder is only read here (its listing and two
// small pictures), never changed.
//
// The converter's work is not here: it is one call of `Converter`, which the
// tab makes itself.

import AppKit
import ConduCore

/// A screenshot of the folder, small enough for the tile.
struct ShotThumb {
    let url: URL
    let image: NSImage
    /// The small picture's size in pixels, for `Tools.fitted`.
    let w: Double
    let h: Double
}

/// How taking a screenshot went.
enum ShotOutcome {
    /// Handed over as `url`; `png` is its bytes when it is to be copied too.
    case taken(url: URL, png: Data?)
    /// The user left macOS' picker without picking: nothing is said.
    case cancelled
    /// Nothing was made; `why` is ready to show.
    case failed(why: String)
}

enum ToolsJobs {
    /// The tile shows this many of the newest.
    static let shown = 3
    /// The longest side of a small picture, in pixels: about twice what the tile shows.
    static let thumbSide = 240
    /// A larger picture isn't put on the clipboard: the clipboard history wouldn't keep it anyway.
    static let mostCopied = MacPasteboard.biggestPicture

    /// The newest PNG pictures of `folder`, small, newest first. Only reads;
    /// a folder that isn't there gives none. Never on the main thread.
    static func newest(in folder: URL) -> [ShotThumb] {
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        let files: [(path: String, changed: Date)] = names.compactMap { name in
            // (Hidden files, and the half-copied files some apps leave, start with a dot.)
            guard !name.hasPrefix(".") else { return nil }
            let path = folder.appendingPathComponent(name).path
            guard let changed = (try? fm.attributesOfItem(atPath: path))?[.modificationDate] as? Date else { return nil }
            return (path, changed)
        }
        return Tools.newest(files, most: shown).compactMap { path in
            let url = URL(fileURLWithPath: path)
            guard let cg = PictureTools.small(url, side: thumbSide) else { return nil }
            return ShotThumb(url: url, image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
                             w: Double(cg.width), h: Double(cg.height))
        }
    }

    /// Takes a screenshot and hands it to `folder`. `copy` asks for its bytes
    /// back, to put on the clipboard. Never on the main thread: it waits for
    /// macOS' tool, and for the user while they pick an area.
    static func shoot(_ mode: ShotMode, display: Int, sound: Bool, copy: Bool, into folder: URL, gate: FileGate,
                      screen: ScreenSource) -> ShotOutcome {
        let noAnswer = tr("macOS' screenshot tool didn't answer")
        let work: URL
        do { work = try gate.workFolder() } catch {
            Log.debug("screenshot: no work folder: \(type(of: error))")
            return .failed(why: noAnswer)
        }
        defer {
            do { try gate.remove(work) } catch { Log.debug("screenshot: the work folder stays: \(type(of: error))") }
        }
        let file = work.appendingPathComponent("shot.png")
        switch screen.capture(mode, display: display, sound: sound, to: file) {
        case .cancelled: return .cancelled
        case .failed: return .failed(why: noAnswer)
        case .taken: break
        }
        // Named when it was taken, not when the button was pressed: picking an area can take a while.
        let name = Tools.shotName(Now.date, calendar: .current)
        let placed: URL
        do {
            placed = try gate.deliver(file, to: folder, base: name, ext: "png", create: true)
        } catch {
            Log.debug("screenshot: it couldn't be handed over: \(type(of: error))")
            return .failed(why: tr("The screenshots folder can't be written to"))
        }
        guard copy else { return .taken(url: placed, png: nil) }
        let size = ((try? FileManager.default.attributesOfItem(atPath: placed.path))?[.size] as? NSNumber)?.intValue ?? 0
        guard size > 0, size <= mostCopied else { return .taken(url: placed, png: nil) }
        return .taken(url: placed, png: try? Data(contentsOf: placed))
    }
}
