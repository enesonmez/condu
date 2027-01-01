// What a new version brought, in a few lines: the popup after an update leads
// to them, and Settings keeps them on a page. They come with the app, so
// nothing is asked of the internet for them. (pure)
//
// A version with something to tell replaces `version` and `rows`. One that only
// mends things leaves both as they are, and nobody is told anything.
//
// The first three are also read before the update, by those who have an older
// Condu: scripts/update-news.py puts them into the updates' file. It reads
// this one as text, so a row stays on one line.

public enum News {
    /// The version the lines are about.
    public static let version = "0.3.0"

    static let rows: [SettingRow] = [
        ("look", "A new look in every tab", "What matters most stands large at the left. Pick the colours in Settings, Island."),
        ("tabs", "All tabs in one row at the top", "One click each. Rest the pointer on one and it says its name."),
        ("edge", "The island's lower edge shows how far something is", "A song, a timer, or the last hour before an event."),
        ("countdown", "A countdown to your next event", "In the last hour before it, the closed island shows the minutes."),
        ("ask", "Condu asks once more before it deletes", "For a note, and for the clipboard's whole history."),
        ("battery", "Easier on the battery", "While the display sleeps, Condu does next to nothing."),
    ].map { SettingRow(SettingsModel.actionTable, "news-" + $0.0, $0.1, $0.2, .info) }
        + [SettingRow(SettingsModel.actionTable, "changes", "Every change", "On GitHub, in English.", .button(title: "Open"))]

    /// Whether to tell of them at this start. `last` is the version that ran before on this data; those before 0.3.0
    /// didn't note theirs, and then `used` says whether there was one. Nothing is new to who has just got Condu.
    public static func due(last: String?, used: Bool) -> Bool {
        last.map { Versions.isNewer(version, than: $0) } ?? used
    }
}
