// Taking a picture of the screen, for the Tools tab. macOS' own tool does
// it (`/usr/sbin/screencapture`, started through `Run.swift`), with macOS'
// own way of picking an area or a window. Condu itself never reads the
// screen: no call that returns the screen's pixels is made anywhere.
//
// macOS lets a program see other apps' windows only with the Screen
// Recording permission. Without it a picture shows the desktop picture and
// Condu's own windows and nothing else. A picture that `screencapture` takes
// on Condu's behalf counts as Condu's for that permission, so it is Condu
// that has to hold it. Where it stands is looked up without asking
// (`permission`); macOS' question comes up only from `request`, which is
// called from the user's click on a screenshot button or from their
// screenshot key, never by itself and never from `capture`: the caller
// decides.
//
// macOS doesn't say whether the user was ever asked, so a missing permission
// is `.unasked` until `request` has been called in this run of the app and
// `.refused` after that. Nothing about it is kept on disk: the permission is
// tied to the build, and what was remembered would be wrong after a rebuild.
//
// `ScriptedScreen` is the twin for tests: it reads nothing of the real
// screen and macOS is never asked.

import AppKit
import ConduCore
import CoreGraphics
import Foundation
import ImageIO

public enum ShotResult: String, Equatable {
    /// The picture is in the file that was named.
    case taken
    /// The user left macOS' picker without picking (Escape).
    case cancelled
    case failed
}

public protocol ScreenSource: AnyObject {
    /// Where the Screen Recording permission stands. Never brings up macOS' question.
    var permission: Permission { get }
    /// Lets macOS ask for the permission (it does so once; later this does
    /// nothing). Only from the user's click or key.
    func request()
    /// Takes a screenshot into `file` (a PNG in one of Condu's own work
    /// folders; it isn't there yet). `.area` lets the user pick with macOS'
    /// picker and waits for them; `.screen` takes the whole of display
    /// `display` (1 is the main one). Never on the main thread: it waits.
    func capture(_ mode: ShotMode, display: Int, sound: Bool, to file: URL) -> ShotResult
}

public final class MacScreen: ScreenSource {
    /// The picker waits for a person; the whole screen is quick.
    static let areaTimeout: TimeInterval = 300
    static let screenTimeout: TimeInterval = 20

    private let runner: Runner
    private let lock = NSLock()
    private var asked = false

    public init(runner: Runner) {
        self.runner = runner
    }

    public var permission: Permission {
        // Only looks: this call never brings up macOS' question.
        if CGPreflightScreenCaptureAccess() { return .allowed }
        lock.lock()
        defer { lock.unlock() }
        return asked ? .refused : .unasked
    }

    public func request() {
        lock.lock()
        asked = true
        lock.unlock()
        // The one place macOS' question can come from.
        _ = CGRequestScreenCaptureAccess()
    }

    /// What is said to the tool: `-x` (no shutter sound) first when wanted,
    /// then the mode, then the type and the file, which is last.
    static func arguments(_ mode: ShotMode, display: Int, sound: Bool, file: URL) -> [String] {
        var arguments = sound ? [] : ["-x"]
        switch mode {
        case .area: arguments.append("-i")
        case .screen: arguments.append("-D\(display)")
        }
        return arguments + ["-t", "png", file.path]
    }

    public func capture(_ mode: ShotMode, display: Int, sound: Bool, to file: URL) -> ShotResult {
        let arguments = MacScreen.arguments(mode, display: display, sound: sound, file: file)
        let timeout = mode == .area ? MacScreen.areaTimeout : MacScreen.screenTimeout
        guard let ran = runner.run(.screencapture, arguments, in: file.deletingLastPathComponent(), timeout: timeout, stop: nil),
              ran.end == .exited else { return .failed }
        let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue
        if let size = size { return ran.worked && size > 0 ? .taken : .failed }
        // No file: after the picker that is the user pressing Escape; otherwise something went wrong.
        return mode == .area ? .cancelled : .failed
    }
}

/// A screen that is only told, for tests: nothing of the real screen is read and macOS is never asked.
public final class ScriptedScreen: ScreenSource {
    private let gate: FileGate
    private let lock = NSLock()
    private var permissionValue = Permission.allowed
    private var questionCount = 0
    private var log: [String] = []

    /// What this screen says about the permission.
    public var permissionNow: Permission {
        get { lock.lock(); defer { lock.unlock() }; return permissionValue }
        set { lock.lock(); permissionValue = newValue; lock.unlock() }
    }
    /// What macOS "answers" when asked: `permissionNow` becomes this after `request()`.
    public var answer: Permission = .refused
    /// How often macOS would have asked (calls of `request()`).
    public var questions: Int { lock.lock(); defer { lock.unlock() }; return questionCount }
    /// What was asked, in order: "area", "screen 2", and " quiet" appended when sound was false.
    public var captures: [String] { lock.lock(); defer { lock.unlock() }; return log }
    public var result: ShotResult = .taken
    /// Called in the middle of a capture, before the picture is "taken": lets a test hold it or look around.
    public var during: (() -> Void)?

    public init(gate: FileGate) {
        self.gate = gate
    }

    public var permission: Permission { permissionNow }

    public func request() {
        lock.lock()
        questionCount += 1
        permissionValue = answer
        lock.unlock()
    }

    public func capture(_ mode: ShotMode, display: Int, sound: Bool, to file: URL) -> ShotResult {
        lock.lock()
        log.append((mode == .area ? "area" : "screen \(display)") + (sound ? "" : " quiet"))
        lock.unlock()
        during?()
        guard result == .taken else { return result }
        guard let png = ScriptedScreen.picture(), (try? gate.write(png, to: file)) != nil else { return .failed }
        return .taken
    }

    /// A made-up picture, 320 x 200 pixels, of a few coloured blocks.
    static func picture() -> Data? {
        let width = 320, height = 200
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let blocks: [(r: CGFloat, g: CGFloat, b: CGFloat, rect: CGRect)] = [
            (0.12, 0.14, 0.2, CGRect(x: 0, y: 0, width: 320, height: 200)),
            (0.9, 0.3, 0.25, CGRect(x: 20, y: 110, width: 120, height: 70)),
            (0.2, 0.7, 0.4, CGRect(x: 160, y: 110, width: 140, height: 70)),
            (0.25, 0.5, 0.95, CGRect(x: 20, y: 20, width: 180, height: 70)),
            (0.95, 0.8, 0.2, CGRect(x: 220, y: 20, width: 80, height: 70)),
        ]
        for block in blocks {
            context.setFillColor(red: block.r, green: block.g, blue: block.b, alpha: 1)
            context.fill(block.rect)
        }
        guard let image = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let out = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(out, image, nil)
        return CGImageDestinationFinalize(out) ? data as Data : nil
    }
}

public extension Services {
    var screen: ScreenSource { self.get("screen") { MacScreen(runner: self.runner) as ScreenSource } }
}
