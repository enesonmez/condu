// Taking a picture of the screen, for the Tools tab. macOS' own tool does
// it (`/usr/sbin/screencapture`, started through `Run.swift`), with macOS'
// own way of picking an area or a window. Condu itself never reads the
// screen.
//
// macOS lets a program see other apps' windows only with the Screen
// Recording permission. Where it stands is looked up without asking
// (`permission`); macOS' question comes up only from `request`, which is
// called from the user's click on a screenshot button or from their
// screenshot key, never by itself.

import AppKit
import ConduCore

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
