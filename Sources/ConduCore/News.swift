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
    public static let version = "0.4.0"

    static let rows: [SettingRow] = [
        ("settings", "Settings, drawn anew", "Seven pages in place of fourteen. Everything you have set stays as it is."),
        ("before", "What an update brings, before you install it", "From the next one on, in the island and in Settings."),
        ("keys", "Every key on one page", "To change one, press the new keys."),
        ("preview", "The island in Settings", "It changes before your eyes as you pick colours and sizes."),
        ("signs", "Each tab's settings behind its own sign", "In Settings, Tabs, at the top."),
        ("defaults", "Back to the default settings", "One button, in Settings, About Condu. Your notes and data stay."),
    ].map { SettingRow(SettingsModel.actionTable, "news-" + $0.0, $0.1, $0.2, .info) }
        + [SettingRow(SettingsModel.actionTable, "changes", "Every change", "On GitHub, in English.", .button(title: "Open"))]

    /// Whether to tell of them at this start. `last` is the version that ran before on this data; those before 0.3.0
    /// didn't note theirs, and then `used` says whether there was one. Nothing is new to who has just got Condu.
    public static func due(last: String?, used: Bool) -> Bool {
        last.map { Versions.isNewer(version, than: $0) } ?? used
    }
}
