// How little Condu does when there is nothing to do, counted by the kernel: how often it wakes the Mac, and how much
// it computes. Limits, not measurements (docs/footprint.md has those): they fail when something ticks that shouldn't.

import Darwin
import Foundation
import Testing

@Suite(.serialized) struct QuietE2E {
    /// Wake-ups and millions of instructions a second, over `seconds`.
    private func costs(_ app: Condu, _ seconds: Double = 4) throws -> (wakes: Double, work: Double) {
        func read() throws -> (UInt64, UInt64) {
            var info = rusage_info_v4()
            let got = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(app.pid, RUSAGE_INFO_V4, $0) }
            }
            guard got == 0 else { throw E2EError(description: "no counts of \(app.pid)") }
            return (info.ri_interrupt_wkups, info.ri_instructions)
        }
        let a = try read()
        Thread.sleep(forTimeInterval: seconds)
        let b = try read()
        return (Double(b.0 - a.0) / seconds, Double(b.1 - a.1) / seconds / 1e6)
    }

    @Test func closedItHardlyWakesAndWithNobodyThereNotAtAll() throws {
        let app = try Condu(config: "[search]\nfiles = false\n")
        defer { app.board.releaseGlobally() }
        #expect(try app.wait { !$0.bool("animating") })
        Thread.sleep(forTimeInterval: 2)
        // The clipboard is looked at 1.4 times a second, screen time four times a minute.
        let closed = try costs(app)
        #expect(closed.wakes < 4 && closed.work < 10, "\(closed)")

        // A timer runs and a tab that measures the Mac is open: the displays go to sleep.
        try app.open("widgets")
        try app.click("timer.start")
        try app.open("taskmgr")
        #expect(try app.wait { $0.bool("open") })
        #expect(try !app.send("displays", ["on": false]).bool("open"))
        #expect(try app.wait { !$0.bool("animating") && !$0.bool("ticking") })
        // (What closing the tab leaves to do is over by then.)
        Thread.sleep(forTimeInterval: 3)
        let asleep = try costs(app, 6)
        #expect(asleep.wakes < 1 && asleep.work < 5, "\(asleep)")

        // Back again: what was copied meanwhile is there, and the timer still runs.
        app.copy("copied while the displays slept")
        try app.send("displays", ["on": true])
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 1 })
        #expect(try app.panel("widgets").string("timer") == "running")
        #expect(try app.open("taskmgr").bool("open"))
    }
}
