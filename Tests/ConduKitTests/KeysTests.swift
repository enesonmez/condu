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
        /// How many gates macOS still gives.
        var gives = Int.max
        var lost = 0
        lazy var keys = MacKeys(trusted: { self.trusted }, tap: { taking, _ in
            guard self.gates.count < self.gives else { return nil }
            self.taking.append(taking)
            self.gates.append(Gate())
            return self.gates.last
        })
        func start(taking: Bool = true, capsLock: Bool = true) -> Bool { keys.start(taking: taking, capsLock: capsLock, { _ in true }, lost: { self.lost += 1 }) }
    }

    /// A key of the top row, as macOS sends it: its number, then 0A going down or 0B going up.
    static func key(_ data1: Int, held: NSEvent.ModifierFlags = []) throws -> CGEvent {
        let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: held, timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                                   data1: data1, data2: -1)
        return try #require(e?.cgEvent)
    }

    /// The key "louder" going down.
    static func louder() throws -> CGEvent { try key(0x0A00) }

    @Test func withoutThePermissionThereIsNoGate() {
        let mac = Mac()
        mac.trusted = false
        #expect(!mac.start() && mac.gates.isEmpty)
    }

    @Test func theGateGoesByItselfWithinASecondOfThePermission() {
        let mac = Mac()
        #expect(mac.start() && mac.gates.count == 2 && mac.gates.allSatisfy { $0.on == 1 })
        mac.trusted = false
        // No event comes any more: only time passes.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: MacKeys.looksEvery * 1.5))
        #expect(mac.gates.allSatisfy { $0.down == 1 } && mac.lost == 1)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: MacKeys.looksEvery * 1.5))
        #expect(mac.gates[0].down == 1 && mac.lost == 1, "once, and the looking has ended too")
        mac.trusted = true
        #expect(mac.start() && mac.gates.count == 4)
        mac.keys.stop()
        #expect(mac.gates.allSatisfy { $0.down == 1 } && mac.lost == 1)
    }

    /// macOS 27.3 says "Condu sends events" of all that a taking gate hands on: only what may be taken goes through one.
    @Test func onlyTheVolumeKeysGoThroughAGateThatCanTake() {
        let both = Mac(), listening = Mac()
        #expect(both.start() && both.taking == [true, false])
        #expect(listening.start(taking: false) && listening.taking == [false])
        #expect(both.start(capsLock: false) && both.taking == [true, false, true], "without Caps Lock no modifier key is listened to")
        both.keys.stop()
        listening.keys.stop()
    }

    @Test func halfOfTheGatesIsNone() {
        let mac = Mac()
        mac.gives = 1
        #expect(!mac.start() && mac.gates.count == 1 && mac.gates[0].down == 1 && mac.lost == 0)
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
        #expect(mac.keys.start(taking: true, capsLock: true, { told.append($0); return true }, lost: {}))
        let event = try Self.louder()
        #expect(mac.keys.seen(event.type, event) && told == [.volumeUp(fine: false)])
        let letter = try #require(CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true))
        #expect(!mac.keys.seen(letter.type, letter) && told.count == 1)
        mac.keys.stop()
    }

    @Test func theOtherKeysAndTheFineStepAreReadAsSuch() throws {
        let mac = Mac()
        var told: [KeyEvent] = []
        #expect(mac.keys.start(taking: true, capsLock: true, { told.append($0); return true }, lost: {}))
        for event in [try Self.key(0x070A00), try Self.key(0x010A00), try Self.key(0x0A00, held: [.shift, .option]), try Self.key(0x0A00, held: .shift)] {
            #expect(mac.keys.seen(event.type, event))
        }
        #expect(told == [.mute, .volumeDown(fine: false), .volumeUp(fine: true), .volumeUp(fine: false)])
        mac.keys.stop()
    }

    /// Otherwise the app in front gets half a key press.
    @Test func aKeyGoingUpGoesWhereItsPressWent() throws {
        let mac = Mac()
        var take = true
        #expect(mac.keys.start(taking: true, capsLock: true, { _ in take }, lost: {}))
        let down = try Self.louder(), up = try Self.key(0x0B00)
        #expect(mac.keys.seen(down.type, down) && mac.keys.seen(up.type, up))
        take = false
        #expect(!mac.keys.seen(down.type, down) && !mac.keys.seen(up.type, up))
        mac.keys.stop()
    }
}
