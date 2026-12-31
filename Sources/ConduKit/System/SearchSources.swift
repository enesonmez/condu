// Where Search looks: the apps on this Mac, and files by name from the Mac's
// own index (Spotlight's); and the clipboard (`MacPasteboard`). Nothing is read
// from inside any file, and nothing leaves the Mac.

import AppKit
import ConduCore

/// What a tab may ask about a file: is it there, and how the Finder shows it.
public protocol FileLook: AnyObject {
    func exists(_ path: String) -> Bool
    func isFolder(_ path: String) -> Bool
    func icon(_ path: String) -> NSImage?
}

public protocol SearchSources: FileLook {
    /// The apps, read in the background; `done` is called on the main thread.
    func apps(_ done: @escaping ([SearchResult]) -> Void)
    /// Files whose name has `query` in it, newest first; an earlier question that is still open is dropped.
    func files(_ query: String, _ done: @escaping ([String]) -> Void)
    func cancelFiles()
}

public final class MacSearchSources: NSObject, SearchSources {
    private var cached: [SearchResult] = []
    private var cachedAt = Date.distantPast
    private var query: NSMetadataQuery?
    private var observer: NSObjectProtocol?
    private var icons: [String: NSImage] = [:]

    static let appFolders = ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/Applications/Utilities",
                             "/System/Library/CoreServices/Applications", NSHomeDirectory() + "/Applications"]

    public func apps(_ done: @escaping ([SearchResult]) -> Void) {
        if Date().timeIntervalSince(cachedAt) < 120, !cached.isEmpty {
            done(cached)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            var seen = Set<String>()
            var out: [SearchResult] = []
            func add(_ path: String) {
                guard seen.insert(path).inserted else { return }
                var name = fm.displayName(atPath: path)
                if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
                out.append(SearchResult(kind: .app, name: name, target: path))
            }
            for folder in MacSearchSources.appFolders {
                for item in (try? fm.contentsOfDirectory(atPath: folder)) ?? [] {
                    let path = folder + "/" + item
                    if item.hasSuffix(".app") { add(path) } else if !item.hasPrefix(".") {
                        // One level down: suites keep their apps in a folder.
                        for inner in (try? fm.contentsOfDirectory(atPath: path)) ?? [] where inner.hasSuffix(".app") { add(path + "/" + inner) }
                    }
                }
            }
            out.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            DispatchQueue.main.async {
                self.cached = out
                self.cachedAt = Date()
                done(out)
            }
        }
    }

    public func files(_ text: String, _ done: @escaping ([String]) -> Void) {
        cancelFiles()
        guard let named = MacSearchSources.named(text) else {
            done([])
            return
        }
        let q = NSMetadataQuery()
        q.predicate = named
        q.searchScopes = [NSMetadataQueryUserHomeScope]
        q.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemFSContentChangeDateKey, ascending: false)]
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: q, queue: .main) { [weak self] _ in
            guard let self = self, self.query === q else { return }
            q.disableUpdates()
            var paths: [String] = []
            let home = NSHomeDirectory()
            for i in 0..<min(q.resultCount, 400) {
                guard let item = q.result(at: i) as? NSMetadataItem, let path = item.value(forAttribute: NSMetadataItemPathKey) as? String
                else { continue }
                // Not the Library (other apps' own files), nor what is inside an app or hidden.
                if path.hasPrefix(home + "/Library/") || path.contains(".app/") || path.contains("/.") || path.hasSuffix(".app") { continue }
                paths.append(path)
                if paths.count >= 60 { break }
            }
            self.cancelFiles()
            done(paths)
        }
        query = q
        q.start()
    }

    /// What Spotlight is asked: every word in the name, in one of its spellings. It throws, which would end the app,
    /// at an "and" or an "or" of a single thing. Nil for no word at all. (Internal, for the tests.)
    static func named(_ text: String) -> NSPredicate? {
        func joined(_ type: NSCompoundPredicate.LogicalType, _ parts: [NSPredicate]) -> NSPredicate? {
            parts.count < 2 ? parts.first : NSCompoundPredicate(type: type, subpredicates: parts)
        }
        return joined(.and, text.split(whereSeparator: \.isWhitespace).compactMap { word in
            joined(.or, SearchRank.spellings(String(word)).map { NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, $0) })
        })
    }

    public func cancelFiles() {
        query?.stop()
        query = nil
        if let o = observer { NotificationCenter.default.removeObserver(o) }
        observer = nil
    }

    public func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    public func isFolder(_ path: String) -> Bool {
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &dir) && dir.boolValue && !path.hasSuffix(".app")
    }

    public func icon(_ path: String) -> NSImage? {
        if let have = icons[path] { return have }
        guard exists(path) else { return nil }
        let img = NSWorkspace.shared.icon(forFile: path)
        if icons.count > 200 { icons.removeAll() }
        icons[path] = img
        return img
    }
}

/// The clipboard, to read what was copied and to copy something back.
public protocol Clipboard: AnyObject {
    var changeCount: Int { get }
    /// What is on it now. Without `pictures` a picture's bytes aren't even taken.
    func read(pictures: Bool) -> PasteboardContent?
    func write(_ content: PasteboardContent)
}

public struct PasteboardContent: Equatable {
    public var text: String?
    public var files: [String] = []
    /// A picture, as PNG.
    public var png: Data?
    /// A picture as it came, in TIFF; only read off the clipboard, turned into PNG later and away from the main thread.
    public var tiff: Data?
    /// A password manager said not to keep this.
    public var concealed = false
    /// Something an app put there for a moment (not the user's copy).
    public var transient = false

    public init(text: String? = nil, files: [String] = [], png: Data? = nil, tiff: Data? = nil, concealed: Bool = false,
                transient: Bool = false) {
        self.text = text
        self.files = files
        self.png = png
        self.tiff = tiff
        self.concealed = concealed
        self.transient = transient
    }
}

public final class MacPasteboard: Clipboard {
    private let board: NSPasteboard
    static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    static let transient = [NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
                            NSPasteboard.PasteboardType("org.nspasteboard.AutoGeneratedType"),
                            NSPasteboard.PasteboardType("com.agilebits.onepassword"),
                            NSPasteboard.PasteboardType("de.petermaurer.TransientPasteboardType")]
    /// Pictures larger than this are not kept.
    static let biggestPicture = 24 * 1024 * 1024

    public init() {
        // Tests name a clipboard of their own, so the user's is left alone.
        if let name = ProcessInfo.processInfo.environment["CONDU_PASTEBOARD"], !name.isEmpty {
            board = NSPasteboard(name: NSPasteboard.Name(name))
        } else {
            board = .general
        }
    }

    public var changeCount: Int { board.changeCount }

    public func read(pictures: Bool) -> PasteboardContent? {
        let types = board.types ?? []
        guard !types.isEmpty else { return nil }
        var c = PasteboardContent()
        c.concealed = types.contains(MacPasteboard.concealed) || types.contains(MacPasteboard.transient[2])
        c.transient = types.contains { MacPasteboard.transient[0...1].contains($0) || $0 == MacPasteboard.transient[3] }
        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            c.files = urls.map(\.path)
            return c
        }
        if let s = board.string(forType: .string), !s.isEmpty {
            c.text = s
            return c
        }
        guard pictures else { return nil }
        // (One that is too large is an answer too. As "nothing there yet" it was asked for four times, some 60 ms
        // each on the main thread, and macOS was made to unpack the PNG into a TIFF.)
        if let png = board.data(forType: .png) {
            if png.count <= MacPasteboard.biggestPicture { c.png = png }
            return c
        }
        if let tiff = board.data(forType: .tiff) {
            if tiff.count <= 4 * MacPasteboard.biggestPicture { c.tiff = tiff }
            return c
        }
        return nil
    }

    public func write(_ content: PasteboardContent) {
        board.clearContents()
        if !content.files.isEmpty {
            board.writeObjects(content.files.map { URL(fileURLWithPath: $0) as NSURL })
        } else if let png = content.png {
            // macOS makes a TIFF of it by itself, for an app that asks for one.
            board.setData(png, forType: .png)
        } else if let text = content.text {
            if content.concealed { board.setString("", forType: MacPasteboard.concealed) }
            board.setString(text, forType: .string)
        }
    }
}

public extension Services {
    var searchSources: SearchSources { self.get("search") { MacSearchSources() as SearchSources } }
    var files: FileLook { searchSources }
    var pasteboard: Clipboard { self.get("pasteboard") { MacPasteboard() as Clipboard } }
}
