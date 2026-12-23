// A minute of what a person does all day, over and over: nothing breaks,
// nothing unexpected is left on the disk, and the app doesn't keep growing.

import ConduCore
import Darwin
import Foundation
import Testing

/// The memory macOS counts against a process (Activity Monitor's "Memory"), in MB.
private func footprintMB(_ pid: Int32) throws -> Double {
    var info = rusage_info_v4()
    let got = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
    }
    guard got == 0 else { throw E2EError(description: "no footprint of \(pid)") }
    return Double(info.ri_phys_footprint) / 1_048_576
}

@Suite(.serialized) struct EnduranceE2E {
    @Test func aMinuteOfUseLeavesNothingBrokenAndNoMemoryBehind() throws {
        let app = try Condu(config: "[search]\nfiles = false\n[island]\nhover_delay_ms = 20\ncollapse_delay_ms = 20\n")
        defer { app.board.releaseGlobally() }
        let tabs = try app.state().strings("tabs")
        let note = try #require(try app.open("notes").strings("fields").first { $0.hasPrefix("note.") })
        func lap(_ n: Int) throws {
            try app.send("hover", ["inside": true])
            #expect(try app.wait(10) { $0.bool("open") })
            for tab in tabs {
                try app.open(tab)
                for dy in [-120.0, 120.0] { try app.send("scroll", ["dy": dy]) }
            }
            try app.open("notes")
            try app.type(note, "Paint for the fence, lap \(n)")
            try app.open("todo")
            try app.type("todo.new", "buy milk \(n)", commit: true)
            try app.click(#require(try app.state().strings("hits").first { $0.hasPrefix("todo.toggle:") }))
            try app.click("todo.fold")
            try app.click("todo.clear")
            try app.open("search")
            try app.type("search.q", "calculator")
            try app.send("setting", ["id": "theme", "value": n % 2 == 0 ? "forest" : "black"])
            app.copy("made-up line \(n % 5)")
            try app.send("hover", ["inside": false])
            #expect(try app.wait(10) { !$0.bool("open") })
            #expect(try app.send("popup", ["title": "Stand-up \(n)"]).dict("popup").string("title") == "Stand-up \(n)")
            try app.send("clock", ["advance": 30.0])
            #expect(try app.state()["popup"] == nil)
        }

        // While something is drawn the number jumps by 20 MB, and at rest macOS now and then holds on to a picture of the
        // window (5 to 8 MB). So it is read with the island closed, three times with a lap between, and the least counts.
        var laps = 0
        func atRest() throws -> Double {
            var least = Double.infinity
            for _ in 0..<3 {
                try lap(laps)
                laps += 1
                for _ in 0..<15 {
                    usleep(200_000)
                    least = min(least, try footprintMB(app.pid))
                }
            }
            return least
        }
        // By laps, not by seconds: on a slower Mac fewer laps would hide the same leak under the limit.
        func work(_ count: Int) throws {
            for _ in 0..<count {
                try lap(laps)
                laps += 1
            }
        }
        // The first laps fill what is filled once (pictures, fonts, the list of apps).
        try work(15)
        let before = try atRest()
        try work(70)
        let after = try atRest()
        // (Six runs on macOS 26.3 differed by -1.2 to 1.1 MB; 80 KB left behind in every lap made 6.8.)
        #expect(after - before < 4, "MB: \(before) at first, \(after) at the end of \(laps) laps")
        #expect(try app.open("notes").bool("open"))
        #expect(try app.panel("notes")["count"] as? Int == 1)
        try app.send("close")
        let allowed: Set<String> = ["config.toml", "s", "state.json", "notes.json", "todos.json", "clipboard.json", "screentime.json",
                                    "wallpapers", "wallpapers/small"]
        #expect(Set(app.dataFiles()).subtracting(allowed).isEmpty, "nothing unexpected, and no .bad")
        app.stop()
        #expect(app.ending == "status 0")
    }
}
