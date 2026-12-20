// What the Settings window asks about macOS' permissions: where each stands,
// and what its button does. Looking never brings up a question. The button
// does, and only while nobody has answered it yet; otherwise it opens the
// page of System Settings where the user can change it.

import AppKit
import ConduCore

struct PermissionDesk {
    let island: IslandController
    private var services: Services { island.services }

    func state(_ need: Need) -> Permission {
        switch need {
        case .accessibility: return services.keys.trusted ? .allowed : .refused
        case .fullDisk: return (island.panel(.notifications) as? NotificationsPanel)?.access ?? .unknown
        case .screenRecording: return services.screen.permission
        case .location: return services.wifi.namesPermission
        case .bluetooth: return services.bluetooth.permission
        case .music: return services.music.permission(.music)
        case .spotify: return services.music.permission(.spotify)
        case .systemEvents: return services.appearance.permission
        }
    }

    /// The user pressed the button beside it; `done` when where it stands may have changed.
    func press(_ need: Need, done: @escaping () -> Void) {
        guard state(need) == .unasked else { return open(need) }
        switch need {
        case .screenRecording: services.screen.request()
        case .location: services.wifi.askForNames()
        case .bluetooth:
            // Its list brings up the question, and fills when that is answered.
            guard island.config.panelOrder.contains(.controls) else { return open(need) }
            island.expand(.controls)
            island.panel(.controls)?.act(Action("ctl.tile", ControlTileID.bluetooth.rawValue))
        case .music: ask(done) { [music = services.music] in _ = music.request(.music) }
        case .spotify: ask(done) { [music = services.music] in _ = music.request(.spotify) }
        case .systemEvents: ask(done) { [appearance = services.appearance] in _ = appearance.request() }
        case .accessibility, .fullDisk: open(need)
        }
        done()
    }

    /// macOS holds the call until the user has answered.
    private func ask(_ done: @escaping () -> Void, _ question: @escaping () -> Void) {
        let work = services.work
        work.run {
            question()
            work.main(done)
        }
    }

    private func open(_ need: Need) {
        let page: SystemSettings.Page
        switch need {
        case .accessibility: page = .accessibility
        case .fullDisk: page = .fullDiskAccess
        case .screenRecording: page = .screenRecording
        case .location: page = .location
        case .bluetooth: page = .bluetoothPrivacy
        case .music, .spotify, .systemEvents: page = .automation
        }
        if let url = URL(string: page.rawValue) { island.open(url) }
        if need == .accessibility { AppServices.accessibilityMayChange() }
    }
}
