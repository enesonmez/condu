// The gate the volume keys come through (`MacKeys`), with a stand-in for the
// real event tap: no key of this Mac is listened to. What counts is that the
// gate never outlives the permission, which froze a Mac once.

import AppKit
@testable import ConduKit
import Testing

@MainActor @Suite struct TheKeysGate {
    final class Gate: KeyTap {
        var on = 0, down = 0
        func switchOn() { on += 1 }
        func tearDown() { down += 1 }
    }

    /// Accessibility as the test says it stands, and every gate that was made.
    final class Mac {
        var trusted = true
        var gates: [Gate] = []
        var taking: [Bool] = []
        var lost = 0
        lazy var keys = MacKeys(trusted: { self.trusted }, tap: { taking, _ in
            self.taking.append(taking)
            self.gates.append(Gate())
            return self.gates.last
        })
        func start(taking: Bool = true) -> Bool { keys.start(taking: taking, { _ in true }, lost: { self.lost += 1 }) }
    }

    /// The key "louder" going down, as macOS sends it.
    static func louder() throws -> CGEvent {
        let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                                   data1: 0x0A00, data2: -1)
        return try #require(e?.cgEvent)
    }

    @Test func withoutThePermissionThereIsNoGate() {
        let mac = Mac()
        mac.trusted = false
        #expect(!mac.start() && mac.gates.isEmpty)
    }

    @Test func theGateGoesByItselfWithinASecondOfThePermission() {
        let mac = Mac()
        #expect(mac.start() && mac.gates.count == 1 && mac.gates[0].on == 1 && mac.taking == [true])
        mac.trusted = false
        // No event comes any more: only time passes.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: MacKeys.looksEvery * 1.5))
        #expect(mac.gates[0].down == 1 && mac.lost == 1)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: MacKeys.looksEvery * 1.5))
        #expect(mac.gates[0].down == 1 && mac.lost == 1, "once, and the looking has ended too")
        mac.trusted = true
        #expect(mac.start() && mac.gates.count == 2)
        mac.keys.stop()
        #expect(mac.gates[1].down == 1 && mac.lost == 1)
    }

    @Test func aGateMacOSSwitchedOffIsSwitchedOnOnlyWhileItIsAllowed() throws {
        let mac = Mac()
        #expect(mac.start())
        let event = try Self.louder()
        #expect(!mac.keys.seen(.tapDisabledByTimeout, event) && mac.gates[0].on == 2)
        mac.trusted = false
        #expect(!mac.keys.seen(.tapDisabledByTimeout, event))
        #expect(mac.gates[0].on == 2 && mac.gates[0].down == 1 && mac.lost == 1, "before, this went on for ever")
        #expect(!mac.keys.seen(event.type, event), "and nothing is taken")
    }

    @Test func aVolumeKeyIsTakenAndOthersPass() throws {
        let mac = Mac()
        var told: [KeyEvent] = []
        #expect(mac.keys.start(taking: true, { told.append($0); return true }, lost: {}))
        let event = try Self.louder()
        #expect(mac.keys.seen(event.type, event) && told == [.volumeUp(fine: false)])
        let letter = try #require(CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true))
        #expect(!mac.keys.seen(letter.type, letter) && told.count == 1)
        mac.keys.stop()
    }
}
