// What the Mac is doing, for the Task Manager: how busy the processors
// are, how much memory is used, how much the disks and the network move,
// and the running programs with their processor time and memory. All from
// calls macOS documents (Mach host statistics, libproc, the I/O Kit's disk
// counters, the interfaces' byte counters). A program of another user
// can't be read without administrator rights and is simply left out.
//
// Ending an app: only apps of the user's own that sit in the Dock, asked to
// quit as their own Quit would; forced only when the user says so again.

import AppKit
import ConduCore
import Darwin
import IOKit

/// One measurement of the whole Mac.
public struct SystemSample {
    /// Processor ticks spent working, and all ticks, since the Mac started.
    public var cpuBusy: UInt64 = 0
    public var cpuAll: UInt64 = 0
    public var memoryUsed: UInt64 = 0
    public var memoryAll: UInt64 = 0
    /// Bytes read and written on all disks, and received and sent on all networks, so far.
    public var diskBytes: UInt64 = 0
    public var netBytes: UInt64 = 0
    public var procs: [ProcSample] = []
    /// When it was taken, on a clock that only counts up (ns).
    public var atNs: UInt64 = 0
    public var cpus = 1
    /// The names macOS shows for the apps that run, by their folder.
    public var names: [String: String] = [:]
    /// The apps among them that may be ended from here, by their folder (found in the same pass as the names).
    public var endable: Set<String> = []
    /// The apps that run, by their folder, and when macOS was asked about them (`names`, `endable`), on `atNs`' clock.
    public var apps: Set<String> = []
    public var namesAtNs: UInt64 = 0

    public init() {}
}

public protocol ProcessSource: AnyObject {
    /// Measures the Mac. Slow enough to be done in the background. `last` is the measurement before:
    /// what macOS said about the apps is taken from it while `TaskLogic.asksNames` says no.
    func sample(after last: SystemSample?) -> SystemSample
    /// Whether the row is an app of the user's own that may be ended from here (for one app; a sample says it for all).
    func canEnd(_ key: String) -> Bool
    /// Asks the app to quit, as its own Quit would; how many were asked.
    func quit(_ key: String) -> Int
    func force(_ key: String)
    func alive(_ key: String) -> Bool
}

public final class MacProcesses: ProcessSource {
    private let timebase: mach_timebase_info_data_t = {
        var t = mach_timebase_info_data_t()
        mach_timebase_info(&t)
        return t
    }()

    /// Never ended from here: Condu itself, and what macOS starts again at once.
    private static let keep: Set<String> = [FileGate.bundleID, "com.apple.finder", "com.apple.dock", "com.apple.loginwindow", "com.apple.systemuiserver"]

    public init() {}

    private func ns(_ ticks: UInt64) -> UInt64 {
        timebase.denom == 0 ? ticks : ticks &* UInt64(timebase.numer) / UInt64(timebase.denom)
    }

    public func sample(after last: SystemSample?) -> SystemSample {
        var s = SystemSample()
        s.atNs = ns(mach_absolute_time())
        s.cpus = max(1, ProcessInfo.processInfo.activeProcessorCount)
        s.memoryAll = ProcessInfo.processInfo.physicalMemory
        readProcessors(&s)
        readMemory(&s)
        s.diskBytes = diskBytes()
        s.netBytes = netBytes()
        s.procs = processes()
        s.apps = Set(s.procs.compactMap { TaskLogic.appFolder($0.path) })
        // Asked about every app at every look, macOS' launchservicesd was four times as busy (docs/footprint.md).
        if let l = last, !TaskLogic.asksNames(apps: s.apps, asked: l.apps, sinceNs: s.atNs &- l.namesAtNs) {
            (s.names, s.endable, s.namesAtNs) = (l.names, l.endable, l.namesAtNs)
            return s
        }
        s.namesAtNs = s.atNs
        for app in NSWorkspace.shared.runningApplications {
            guard let path = app.bundleURL?.path else { continue }
            if let name = app.localizedName { s.names[path] = name }
            if MacProcesses.mayEnd(app) { s.endable.insert(path) }
        }
        return s
    }

    private func readProcessors(_ s: inout SystemSample) {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard ok == KERN_SUCCESS else { return }
        // user, system, idle, nice
        let t = info.cpu_ticks
        s.cpuBusy = UInt64(t.0) + UInt64(t.1) + UInt64(t.3)
        s.cpuAll = s.cpuBusy + UInt64(t.2)
    }

    private func readMemory(_ s: inout SystemSample) {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        guard ok == KERN_SUCCESS else { return }
        var page: vm_size_t = 0
        host_page_size(mach_host_self(), &page)
        // What apps hold, what the system holds, and what was squeezed: not the files macOS keeps ready.
        let used = UInt64(info.internal_page_count) + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        s.memoryUsed = min(s.memoryAll, (used > UInt64(info.purgeable_count) ? used - UInt64(info.purgeable_count) : used) * UInt64(page))
    }

    private func diskBytes() -> UInt64 {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(iterator) }
        var total: UInt64 = 0
        while case let drive = IOIteratorNext(iterator), drive != 0 {
            defer { IOObjectRelease(drive) }
            guard let stats = IORegistryEntryCreateCFProperty(drive, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
            else { continue }
            total &+= (stats["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0
            total &+= (stats["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
        }
        return total
    }

    private func netBytes() -> UInt64 {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return 0 }
        defer { freeifaddrs(list) }
        var total: UInt64 = 0
        var next = list
        while let entry = next {
            defer { next = entry.pointee.ifa_next }
            let flags = Int32(entry.pointee.ifa_flags)
            guard let addr = entry.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK), flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0,
                  let data = entry.pointee.ifa_data else { continue }
            let d = data.assumingMemoryBound(to: if_data.self).pointee
            total &+= UInt64(d.ifi_ibytes) &+ UInt64(d.ifi_obytes)
        }
        return total
    }

    private func processes() -> [ProcSample] {
        let room = Int(proc_listallpids(nil, 0))
        guard room > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: room + 64)
        let n = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride)))
        guard n > 0 else { return [] }
        var out: [ProcSample] = []
        out.reserveCapacity(n)
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in pids.prefix(n) where pid > 0 {
            var info = rusage_info_v2()
            let ok = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
            }
            // Another user's program: not ours to read.
            guard ok == 0, proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { continue }
            out.append(ProcSample(pid: Int(pid), started: Int(truncatingIfNeeded: info.ri_proc_start_abstime), path: String(cString: path),
                                  cpuNs: ns(info.ri_user_time &+ info.ri_system_time), memory: info.ri_phys_footprint))
        }
        return out
    }

    private static func mayEnd(_ app: NSRunningApplication) -> Bool {
        app.activationPolicy == .regular && !keep.contains(app.bundleIdentifier ?? "")
    }

    private func apps(_ key: String) -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.path == key && MacProcesses.mayEnd($0) }
    }

    public func canEnd(_ key: String) -> Bool { !apps(key).isEmpty }

    public func quit(_ key: String) -> Int {
        apps(key).filter { $0.terminate() }.count
    }

    public func force(_ key: String) {
        apps(key).forEach { _ = $0.forceTerminate() }
    }

    public func alive(_ key: String) -> Bool {
        apps(key).contains { !$0.isTerminated }
    }
}

/// A Mac that is only told: what the tests measure, and what they "end".
public final class ScriptedProcesses: ProcessSource {
    /// Given out in turn; the last one again and again (with the clock moved on).
    public var samples: [SystemSample] = []
    public var endable: Set<String> = []
    public private(set) var quits: [String] = []
    public private(set) var forced: [String] = []
    /// How many times a single app was asked about.
    public private(set) var endAsked = 0
    /// An app that doesn't quit when asked.
    public var stubborn: Set<String> = []
    private var taken = 0
    /// How many measurements were asked for.
    public private(set) var looks = 0
    /// How many measurements were handed the one before.
    public private(set) var followed = 0

    public init() {}

    public func sample(after last: SystemSample?) -> SystemSample {
        looks += 1
        if last != nil { followed += 1 }
        guard !samples.isEmpty else { return SystemSample() }
        var s = samples[min(taken, samples.count - 1)]
        s.endable = endable
        if taken >= samples.count { s.atNs += UInt64(taken - samples.count + 1) * 1_000_000_000 }
        taken += 1
        return s
    }

    public func canEnd(_ key: String) -> Bool {
        endAsked += 1
        return endable.contains(key)
    }

    public func quit(_ key: String) -> Int {
        quits.append(key)
        if !stubborn.contains(key) { endable.remove(key) }
        return 1
    }

    public func force(_ key: String) {
        forced.append(key)
        endable.remove(key)
        stubborn.remove(key)
    }

    public func alive(_ key: String) -> Bool { endable.contains(key) }
}

public extension Services {
    var processes: ProcessSource { self.get("processes") { MacProcesses() as ProcessSource } }
}
