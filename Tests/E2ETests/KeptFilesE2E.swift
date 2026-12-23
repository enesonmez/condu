// The data folder as version 0.1.0 leaves it, opened by the app as it is now.
// The texts were written by the app itself on 23 December 2026 (from made-up
// content; only the days were moved, and the link's line added in the same
// form). They are never changed to fit the code: when one no longer opens, a
// user's data wouldn't either. A new form gets a new test beside this one.

import AppKit
import ConduCore
import Foundation
import Testing

@Suite(.serialized) struct KeptFilesE2E {
    /// Name → text. Reminders lie in the year 2100, so none is said or forgotten; screen time is `today`'s, as older days go.
    static func files(today: Int) -> [String: String] {
        [
            // (The key is 32 bytes of any kind. What it sealed stands in calendars.json and clipboard.json.)
            "seal.key": "0123456789abcdef0123456789abcdef",
            "state.json": """
            {
              "tab" : "todo"
            }
            """,
            "notes.json": #"""
            [
              {
                "atMs" : 1798027214670,
                "id" : 2,
                "text" : "Second note"
              },
              {
                "atMs" : 1798027214535,
                "id" : 1,
                "text" : "Paint for the fence\ntwo tins, dark green"
              }
            ]
            """#,
            "todos.json": """
            [
              {
                "addedMs" : 1798027214846,
                "done" : true,
                "due" : 29969820,
                "id" : 1,
                "text" : "Pay rent"
              },
              {
                "addedMs" : 1798027214828,
                "done" : false,
                "id" : 2,
                "text" : "buy milk"
              }
            ]
            """,
            "reminders.json": """
            [
              {
                "at" : 68374080,
                "said" : false,
                "seen" : false,
                "what" : "Tea"
              },
              {
                "at" : 68374090,
                "said" : true,
                "seen" : false,
                "what" : "Dentist"
              }
            ]
            """,
            "calendars.json": #"""
            [
              {
                "colour" : 0,
                "link" : "4NYzW5OnD++4j3TLRynvyp5h\/I\/uihAz3FLZXrwSKmgjpq5e2rVaAOLJPAvCq7kTCZ0IflhW3\/cRAfVawF1KvNFtm7QwAXI8uQ==",
                "name" : "Work"
              }
            ]
            """#,
            "clipboard.json": #"""
            {
              "items" : [
                {
                  "atMs" : 1798027230691,
                  "bytes" : 0,
                  "file" : "",
                  "height" : 0,
                  "id" : 4,
                  "kind" : "files",
                  "mark" : "",
                  "pinned" : true,
                  "secret" : false,
                  "text" : "\/System\/Library\/CoreServices\/Finder.app",
                  "width" : 0
                },
                {
                  "atMs" : 1798027225793,
                  "bytes" : 279,
                  "file" : "0eef0c3efa79eb2f1347.png",
                  "height" : 40,
                  "id" : 3,
                  "kind" : "image",
                  "mark" : "image:0eef0c3efa79eb2f1347.png",
                  "pinned" : false,
                  "secret" : false,
                  "text" : "",
                  "width" : 64
                },
                {
                  "atMs" : 1798027220891,
                  "bytes" : 0,
                  "file" : "",
                  "height" : 0,
                  "id" : 2,
                  "kind" : "text",
                  "mark" : "secret:34C03010-BA64-4DDE-9A9E-C938478FAD1B",
                  "pinned" : false,
                  "secret" : true,
                  "text" : "7\/h9FgGYjG+FlyZpSj5ypgYS6Gvfhk\/D2rYCwqGX27XAie4hBu0G0+GA",
                  "width" : 0
                },
                {
                  "atMs" : 1798027218000,
                  "bytes" : 0,
                  "file" : "",
                  "height" : 0,
                  "id" : 5,
                  "kind" : "link",
                  "mark" : "",
                  "pinned" : false,
                  "secret" : false,
                  "text" : "https:\/\/example.org\/page",
                  "width" : 0
                },
                {
                  "atMs" : 1798027215709,
                  "bytes" : 0,
                  "file" : "",
                  "height" : 0,
                  "id" : 1,
                  "kind" : "text",
                  "mark" : "",
                  "pinned" : false,
                  "secret" : false,
                  "text" : "first made-up line",
                  "width" : 0
                }
              ],
              "lastID" : 5
            }
            """#,
            "shelf.json": #"""
            {
              "move" : true,
              "paths" : [
                "\/System\/Library\/CoreServices\/Finder.app"
              ]
            }
            """#,
            "timer.json": """
            {
              "endsAtMs" : 1798028135525,
              "leftMs" : 899989,
              "state" : "paused",
              "totalMs" : 900000
            }
            """,
            "apps.json": #"""
            [
              {
                "detail" : "",
                "kind" : "app",
                "name" : "Hesap Makinesi",
                "target" : "\/System\/Applications\/Calculator.app"
              }
            ]
            """#,
            "search.json": #"""
            [
              {
                "detail" : "",
                "kind" : "app",
                "name" : "TextEdit",
                "target" : "\/System\/Applications\/TextEdit.app"
              }
            ]
            """#,
            "screentime.json": #"""
            {
              "behind" : {

              },
              "days" : {
                "\#(today)" : {
                  "Code editor" : 120425
                }
              },
              "paths" : {
                "Code editor" : "\/Applications\/Code editor.app"
              }
            }
            """#,
            "controls.json": """
            {
              "bluetooth" : true
            }
            """,
            "notices-closed.json": """
            {
              "2" : 2000
            }
            """,
            "wallpapers/kept.json": #"{"daily":"","yours":[{"screen":"1","path":"\/Library\/Desktop Pictures\/Example.heic"}]}"#,
            "wallpapers/list-calm.json": #"{"pictures":[{"id":"wh-abcd44-jpg","title":""},{"id":"wh-abcd55-jpg","title":""}],"day":20810}"#,
        ]
    }

    @Test func whatTodaysVersionKeptIsAllThereAndStaysReadable() throws {
        let files = Self.files(today: WallClock.today().number)
        let app = try Condu(config: "theme = \"forest\"\n\n[search]\nfiles = false\n", files: files, start: false)
        defer { app.board.releaseGlobally() }
        let pictures = app.data.appendingPathComponent("clipboard")
        try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        try madeUpPNG(true).write(to: pictures.appendingPathComponent("0eef0c3efa79eb2f1347.png"))
        try app.start()

        // The second time it reads what the app has written meanwhile.
        for run in ["as it was", "after a restart"] {
            #expect(try app.send("config").strings("problems").isEmpty)
            #expect(try app.state().string("tab") == (run == "as it was" ? "todo" : "controls"), "the last tab, \(run)")
            func has(_ tab: String, _ want: [String: Int]) throws {
                try app.open(tab)
                #expect(try app.waitPanel(tab) { p in want.allSatisfy { p[$0.key] as? Int == $0.value } }, "\(tab), \(run)")
            }
            try has("notes", ["count": 2])
            try has("todo", ["open": 1, "done": 1, "dated": 1])
            // Its link was opened with the key: it doesn't wait among the ones that couldn't be.
            try has("calendar", ["reminders": 2, "coming": 1, "calendars": 1, "waiting": 0])
            try has("clipboard", ["count": 5, "pinned": 1, "secret": 1])
            #expect(try app.panel("clipboard").dict("kinds").mapValues { $0 as? Int } == ["files": 1, "image": 1, "link": 1, "text": 2])
            try has("shelf", ["count": 1])
            #expect(try app.panel("shelf").bool("move"))
            try has("widgets", ["leftMs": 899_989, "totalMs": 900_000])
            #expect(try app.panel("widgets").string("timer") == "paused")
            try has("search", ["recents": 1])
            #expect(try app.panel("search").strings("row").count == 1)
            try has("screentime", ["apps": 1])
            #expect(try app.panel("screentime").number("weekMs") >= 120_425)
            try has("notifications", ["kept": 1])
            try has("wallpapers", ["pictures": 2])
            for tab in try app.state().strings("tabs") where tab != "controls" { try app.open(tab) }
            try app.open("controls")
            #expect(try app.panel("controls").bool("bluetoothUsed"))
            if run == "as it was" { try app.restart() }
        }

        // The private copy still opens with its key.
        try app.open("clipboard")
        try app.click("clip.copy:2")
        #expect(app.board.string(forType: .string) == "made-up-secret")
        app.stop()

        let left = app.dataFiles()
        #expect(!left.contains { $0.contains(".bad") }, "\(left)")
        #expect(Set(files.keys).isSubset(of: left))
        // The tab doesn't tell what it remembers of the user's own wallpaper: that is read here.
        let own = try JSONDecoder().decode(WallKept.self, from: Data(contentsOf: app.data.appendingPathComponent("wallpapers/kept.json")))
        #expect(own.yours.map(\.path) == ["/Library/Desktop Pictures/Example.heic"])
    }
}
