// Keys that work in every app (⌥Space for Search). Registered with the
// system's own hot key service, which needs no permission: the app is told
// when its combination is pressed and sees no other key. A combination is
// Condu's alone while it runs: macOS else tells every app that wants it, and
// two open at once, without either hearing of the other.

import AppKit
import Carbon.HIToolbox
import ConduCore

public final class Hotkeys {
    public static let shared = Hotkeys()

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [String: (ref: EventHotKeyRef, id: UInt32)] = [:]
    private var nextID: UInt32 = 1
    private var installed = false

    /// What "alt+space" or "ctrl+shift+4" means: a key and what is held with it. Nil when it can't be read.
    static func parse(_ text: String, layout: Data? = currentLayout) -> (key: UInt32, modifiers: UInt32)? {
        let parts = text.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let last = parts.last, !last.isEmpty else { return nil }
        var mods: UInt32 = 0
        for p in parts.dropLast() {
            switch p {
            case "alt", "opt", "option", "⌥": mods |= UInt32(optionKey)
            case "cmd", "command", "⌘": mods |= UInt32(cmdKey)
            case "ctrl", "control", "⌃": mods |= UInt32(controlKey)
            case "shift", "⇧": mods |= UInt32(shiftKey)
            default: return nil
            }
        }
        // A key alone would be taken from every app: there must be something held with it.
        guard mods != 0, let key = keyCodes[last] else { return nil }
        return (last.count == 1 && last >= "a" ? self.key(with: last, in: layout, held: mods) ?? key : key, mods)
    }

    /// The key with `letter` on it: the table below knows the American keyboard, on a German one Y and Z have changed
    /// places. Nil when the layout can't be read. (`held`: one layout, a Dvorak, is another while ⌘ is held.)
    static func key(with letter: String, in layout: Data?, held: UInt32) -> UInt32? {
        layout?.withUnsafeBytes { raw in
            let table = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress
            return (0..<UInt16(kVK_ANSI_KeypadDecimal)).first { key in
                var dead: UInt32 = 0, count = 0, typed: UniChar = 0
                let status = UCKeyTranslate(table, key, UInt16(kUCKeyActionDisplay), (held & UInt32(cmdKey)) >> 8, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                            &dead, 1, &count, &typed)
                return status == noErr && count == 1 && String(utf16CodeUnits: [typed], count: 1) == letter
            }.map(UInt32.init)
        }
    }

    /// The keyboard the user writes with; with Russian or Greek the one macOS takes the shortcuts from.
    /// shortcut: looked up when a key is set, so after a change of keyboard the old place holds until the next start or change of the settings.
    static var currentLayout: Data? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let table = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        return Unmanaged<CFData>.fromOpaque(table).takeUnretainedValue() as Data
    }

    static let keyCodes: [String: UInt32] = {
        var k: [String: UInt32] = [
            "space": UInt32(kVK_Space), "return": UInt32(kVK_Return), "enter": UInt32(kVK_Return), "tab": UInt32(kVK_Tab),
            "escape": UInt32(kVK_Escape), "esc": UInt32(kVK_Escape), "f1": UInt32(kVK_F1), "f2": UInt32(kVK_F2), "f3": UInt32(kVK_F3),
            "f4": UInt32(kVK_F4), "f5": UInt32(kVK_F5), "f6": UInt32(kVK_F6), "f7": UInt32(kVK_F7), "f8": UInt32(kVK_F8),
            "f9": UInt32(kVK_F9), "f10": UInt32(kVK_F10), "f11": UInt32(kVK_F11), "f12": UInt32(kVK_F12),
        ]
        let letters: [(String, Int)] = [
            ("a", kVK_ANSI_A), ("b", kVK_ANSI_B), ("c", kVK_ANSI_C), ("d", kVK_ANSI_D), ("e", kVK_ANSI_E), ("f", kVK_ANSI_F),
            ("g", kVK_ANSI_G), ("h", kVK_ANSI_H), ("i", kVK_ANSI_I), ("j", kVK_ANSI_J), ("k", kVK_ANSI_K), ("l", kVK_ANSI_L),
            ("m", kVK_ANSI_M), ("n", kVK_ANSI_N), ("o", kVK_ANSI_O), ("p", kVK_ANSI_P), ("q", kVK_ANSI_Q), ("r", kVK_ANSI_R),
            ("s", kVK_ANSI_S), ("t", kVK_ANSI_T), ("u", kVK_ANSI_U), ("v", kVK_ANSI_V), ("w", kVK_ANSI_W), ("x", kVK_ANSI_X),
            ("y", kVK_ANSI_Y), ("z", kVK_ANSI_Z), ("0", kVK_ANSI_0), ("1", kVK_ANSI_1), ("2", kVK_ANSI_2), ("3", kVK_ANSI_3),
            ("4", kVK_ANSI_4), ("5", kVK_ANSI_5), ("6", kVK_ANSI_6), ("7", kVK_ANSI_7), ("8", kVK_ANSI_8), ("9", kVK_ANSI_9),
        ]
        for (name, code) in letters { k[name] = UInt32(code) }
        return k
    }()

    /// What was pressed where a new combination is waited for.
    enum Pressed: Equatable {
        case combo(String)
        /// ⌫: no key at all.
        case none
        case cancel
        /// Why it can't be one, in the user's language.
        case hint(String)
    }

    static func pressed(_ key: UInt16, _ flags: NSEvent.ModifierFlags, layout: Data? = currentLayout) -> Pressed {
        let held = flags.intersection([.control, .option, .shift, .command])
        if held.isEmpty, Int(key) == kVK_Escape { return .cancel }
        if held.isEmpty, Int(key) == kVK_Delete || Int(key) == kVK_ForwardDelete { return .none }
        // Alone or with ⇧ it would be missing from everything the user writes.
        guard !held.subtracting(.shift).isEmpty else { return .hint(tr("Hold ⌃, ⌥ or ⌘ with it.")) }
        guard held != .command else { return .hint(tr("⌘ alone belongs to the apps. Hold ⌃, ⌥ or ⇧ as well.")) }
        let words = [(NSEvent.ModifierFlags.control, "ctrl"), (.option, "alt"), (.shift, "shift"), (.command, "cmd")].filter { held.contains($0.0) }.map(\.1)
        // Whatever `parse` reads as this very key: a letter is where the user's keyboard has it.
        let names = keyCodes.keys.filter { !["enter", "esc"].contains($0) }.sorted()
        let found = names.lazy.map { (words + [$0]).joined(separator: "+") }.first { parse($0, layout: layout)?.key == UInt32(key) }
        return found.map(Pressed.combo) ?? .hint(tr("That key can't be used."))
    }

    /// Whether macOS would give the combination now: asked by taking it for a moment.
    func free(_ combo: String) -> Bool {
        let given = set("trial", combo) {}
        set("trial", "") {}
        return given
    }

    /// The same, each key by itself: "⌥", "Space".
    static func caps(_ text: String) -> [String] {
        let all = shown(text), signs = all.prefix { "⌃⌥⇧⌘".contains($0) }
        return signs.map(String.init) + (all.count > signs.count ? [String(all.dropFirst(signs.count))] : [])
    }

    /// How a combination is shown: "⌥Space".
    public static func shown(_ text: String) -> String {
        let parts = text.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let last = parts.last else { return "" }
        var out = ""
        for p in parts.dropLast() {
            switch p {
            case "ctrl", "control", "⌃": out += "⌃"
            case "alt", "opt", "option", "⌥": out += "⌥"
            case "shift", "⇧": out += "⇧"
            case "cmd", "command", "⌘": out += "⌘"
            default: break
            }
        }
        return out + (last.count == 1 ? last.uppercased() : last.prefix(1).uppercased() + last.dropFirst())
    }

    /// Makes `combo` call `action`; an empty or unreadable one only takes the old one away. False when macOS refused it.
    @discardableResult
    public func set(_ name: String, _ combo: String, _ action: @escaping () -> Void) -> Bool {
        if let old = refs[name] {
            UnregisterEventHotKey(old.ref)
            handlers[old.id] = nil
            refs[name] = nil
        }
        guard let (key, mods) = Hotkeys.parse(combo) else { return combo.isEmpty }
        install()
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x434E4455), id: id)   // "CNDU"
        guard RegisterEventHotKey(key, mods, hotKeyID, GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &ref) == noErr, let made = ref else {
            Log.debug("hot key \(name) is taken by something else")
            return false
        }
        refs[name] = (made, id)
        handlers[id] = action
        return true
    }

    public func removeAll() {
        for (_, r) in refs { UnregisterEventHotKey(r.ref) }
        refs.removeAll()
        handlers.removeAll()
    }

    private func install() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &id)
            if status == noErr { DispatchQueue.main.async { Hotkeys.shared.handlers[id.id]?() } }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
