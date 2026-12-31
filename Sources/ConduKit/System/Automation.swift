// Whether Condu may send Apple events to another app (macOS' Automation
// permission), found out without macOS asking, or with: `asking` waits for
// the user's answer, so never on the main thread and only after a click.
// The app has to be running for macOS to say anything. And the events
// themselves, with the codes of the apps' own dictionaries (`sdef`): they wait
// for the answer, so not on the main thread either.

import AppKit
import ConduCore

enum Automation {
    /// macOS' number for "this app may not send Apple events to that one".
    static let notPermitted = -1743
    /// And for "the user would have to be asked first".
    private static let wouldAsk = -1744

    static func look(_ bundleID: String, asking: Bool) -> Permission {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else { return .unknown }
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let address = target.aeDesc else { return .unknown }
        let status = AEDeterminePermissionToAutomateTarget(address, AEEventClass(typeWildCard), AEEventID(typeWildCard), asking)
        switch Int(status) {
        case 0: return .allowed
        case notPermitted: return .refused
        case wouldAsk: return .unasked
        default: return .unknown
        }
    }

    static func code(_ four: String) -> OSType { four.utf8.reduce(0) { $0 << 8 | OSType($1) } }

    /// What is meant: a `want`, named by `data` in the way `form` says, of `container` (the app, if none).
    static func thing(_ want: String, _ form: String, _ data: NSAppleEventDescriptor,
                      of container: NSAppleEventDescriptor?) -> NSAppleEventDescriptor {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: code(want)), forKeyword: AEKeyword(keyAEDesiredClass))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: code(form)), forKeyword: AEKeyword(keyAEKeyForm))
        record.setDescriptor(data, forKeyword: AEKeyword(keyAEKeyData))
        record.setDescriptor(container ?? .null(), forKeyword: AEKeyword(keyAEContainer))
        return record.coerce(toDescriptorType: typeObjectSpecifier) ?? record
    }

    static func property(_ name: String, of container: NSAppleEventDescriptor? = nil) -> NSAppleEventDescriptor {
        thing("prop", "prop", NSAppleEventDescriptor(typeCode: code(name)), of: container)
    }

    /// Asks for one thing and waits for it, two seconds at most.
    static func get(_ what: NSAppleEventDescriptor, at address: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        let reply = try tell("core", "getd", [keyDirectObject: what], at: address)
        guard let given = reply.paramDescriptor(forKeyword: keyDirectObject) else { throw failure(errAEDescNotFound) }
        return given
    }

    static func set(_ what: NSAppleEventDescriptor, to value: NSAppleEventDescriptor, at address: NSAppleEventDescriptor, seconds: Double = 2) throws {
        try tell("core", "setd", [keyDirectObject: what, AEKeyword(keyAEData): value], at: address, seconds: seconds)
    }

    /// One event; what the app itself says went wrong is an error too.
    @discardableResult
    static func tell(_ suite: String, _ event: String, _ with: [AEKeyword: NSAppleEventDescriptor] = [:],
                     at address: NSAppleEventDescriptor, seconds: Double = 2) throws -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(eventClass: code(suite), eventID: code(event), targetDescriptor: address,
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        for (key, value) in with { event.setParam(value, forKeyword: key) }
        let reply = try event.sendEvent(options: .defaultOptions, timeout: seconds)
        if let error = reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber))?.int32Value, error != 0 { throw failure(Int(error)) }
        return reply
    }

    private static func failure(_ code: Int) -> NSError { NSError(domain: NSOSStatusErrorDomain, code: code) }
}
