// Every text in every language. Whatever the other tests bring up is looked at
// here as well, without a line in them: each text asked for with `tr` has its
// line in every language file (`listen`), and each state of a tab and each popup
// is drawn once more in every language, where no text may be cut that is whole
// in English (`fits`). A text no test brings up is not seen here;
// `scripts/check-lang.py` sees those written at the call itself.

import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

enum Languages {
    /// All but English, with their lines.
    static let all: [(lang: Lang, lines: [String: String])] = Lang.allCases.filter { $0 != .en }.map { lang in
        let file = AppResources.url("lang")!.appendingPathComponent("\(lang.rawValue).txt")
        return (lang, I18n.parse((try? String(contentsOf: file, encoding: .utf8)) ?? ""))
    }

    /// Names, the same in every language.
    private static let names = Set(["", "config.toml", "Siri", "Time Machine"] + AILinks.all.map(\.name) + Lang.allCases.map(\.nativeName))
    private static let lock = NSLock()
    private static var told = Set<String>()
    /// The texts made so far, to know one again that a tab keeps and draws later.
    private static var made: [String: (key: String, values: [String])] = [:]
    /// Those made by the draw under way: they are in its language.
    private static var fresh: Set<String>?

    /// `CONDU_LANG=de make shots` writes the pictures of that language too.
    private static let shown = ProcessInfo.processInfo.environment["CONDU_LANG"].flatMap(Lang.from(code:))

    static func listen() {
        guard I18n.asked == nil else { return }
        I18n.asked = { key, values in
            lock.lock()
            defer { lock.unlock() }
            let text = I18n.fill(I18n.shared.text(key), values)
            if fresh == nil { made[text] = (key, values) } else { fresh?.insert(text) }
            guard !names.contains(key), told.insert(key).inserted else { return }
            let without = all.filter { $0.lines[key] == nil }.map(\.lang.rawValue)
            if !without.isEmpty { Issue.record("no line for \"\(key)\" in \(without.joined(separator: ", "))") }
        }
    }

    /// `text` in the language of `lines`, when it was made in another one.
    private static func translated(_ text: String, _ lines: [String: String]) -> String {
        lock.lock()
        defer { lock.unlock() }
        guard fresh?.contains(text) != true, let m = made[text] else { return text }
        return I18n.fill(lines[m.key] ?? m.key, m.values.map { made[$0]?.key == $0 ? lines[$0] ?? $0 : $0 })
    }

    /// Whether `a` loses its end or has a word broken in two.
    private static func isCut(_ a: NSAttributedString, in room: CGSize) -> Bool {
        guard a.length > 0 else { return false }
        let words = a.string
        var look = a.attributes(at: 0, effectiveRange: nil)
        let oneLine = (look[.paragraphStyle] as? NSParagraphStyle)?.lineBreakMode == .byTruncatingTail
        look[.paragraphStyle] = nil
        func width(_ s: Substring) -> CGFloat { NSAttributedString(string: String(s), attributes: look).size().width }
        if oneLine { return width(words[...]) > room.width }
        // (Chinese, Japanese and Korean may break anywhere.)
        if words.split(separator: " ").contains(where: { $0.unicodeScalars.allSatisfy { $0.value < 0x1100 } && width($0) > room.width }) { return true }
        let whole = NSAttributedString(string: words, attributes: look)
            .boundingRect(with: CGSize(width: room.width, height: 10_000), options: .usesLineFragmentOrigin)
        return whole.height > room.height + 1
    }

    static func fits(_ name: String, w: Double, h: Double, theme: Theme, sourceLocation: SourceLocation = #_sourceLocation,
                     _ draw: (Painter, Rect) -> Void) {
        guard !TextWork.counting else { return }
        let before = I18n.shared.lang
        defer {
            fresh = nil
            I18n.shared.use(before, entries: all.first { $0.lang == before }?.lines ?? [:])
        }
        func drawn(_ lang: Lang, _ lines: [String: String]) -> [(words: String, cut: Bool)] {
            fresh = []
            I18n.shared.use(lang, entries: lines)
            var overflow: [String] = []
            let texts = TextWork.look(instead: { translated($0, lines) }) {
                // Nobody looks at this picture, unless it is asked for: a small one is quicker.
                let (image, painter) = Painter.picture(width: w, height: h, scale: lang == shown ? 2 : 0.05, theme: theme) { p in
                    let room = Rect(x: 0, y: 0, w: w, h: h)
                    p.fill(room, theme.tint.alpha(1))
                    p.bounds = room
                    draw(p, room)
                }
                overflow = painter?.overflow ?? []
                if lang == shown, let image = image { Draw.save(image, "\(lang.rawValue)/\(name)") }
            }
            #expect(overflow.isEmpty, "\(name) in \(lang.rawValue): \(overflow.joined(separator: "; "))", sourceLocation: sourceLocation)
            return texts.map { ($0.text.string, isCut($0.text, in: $0.room.size)) }
        }
        let english = drawn(.en, [:]), same = Set(english.map(\.words))
        // A text of Condu's own has to be whole in English as well; one with a name in it can be of any length.
        let own = english.filter { $0.cut && all[0].lines[$0.words] != nil }.map(\.words)
        #expect(own.isEmpty, "\(name): cut: \(own.joined(separator: "; "))", sourceLocation: sourceLocation)
        for (lang, lines) in all {
            let texts = drawn(lang, lines)
            // (What reads the same in English is not Condu's: a name, a notification.)
            let cut = texts.enumerated().filter { i, t in
                t.cut && !same.contains(t.words) && !(texts.count == english.count && english[i].cut)
            }.map { $0.element.words }
            #expect(cut.isEmpty, "\(name) in \(lang.rawValue): cut: \(cut.joined(separator: "; "))", sourceLocation: sourceLocation)
        }
    }

    /// A popup, on a screen with a notch and on one without.
    static func fits(_ popup: Popup) {
        for screen in [ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33),
                       ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)] {
            let layout = Placement.layout(screen, IslandConfig(), popup.size)
            fits("popup \(popup.title.replacingOccurrences(of: "/", with: "-")) \(screen.id)", w: layout.rect.w, h: layout.rect.h, theme: Theme()) { p, _ in
                PopupDrawing.draw(p, popup, layout, notch: screen.hasNotch && layout.hanging)
            }
        }
    }
}

@Suite struct LanguageTests {
    /// Condu reads the time of a reminder as digits or in English, whatever language it speaks.
    @Test func theExampleOfAReminderIsOneInEveryLanguage() throws {
        let morning = TestClock.monday.number * 1440 + 9 * 60
        for (lang, lines) in Languages.all {
            let example = try #require(lines["call mum 6pm"])
            guard case .success(let it) = ReminderWords.read(example, picked: TestClock.monday, now: morning) else {
                Issue.record("\(lang.rawValue): \(example)")
                continue
            }
            #expect(it.at == TestClock.monday.number * 1440 + 18 * 60, "\(lang.rawValue): \(example)")
            // The task's stands in a sentence: up to the last digit is what the user would type.
            let task = try #require(lines["Add a task, such as “pay rent friday”"])
            let typed = task.lastIndex(where: \.isNumber).map { String(task[...$0]) } ?? task
            #expect(Todos.parse(typed, now: morning)?.due == it.at, "\(lang.rawValue): \(task)")
        }
    }

    /// The timer's words as in macOS' Clock, the whole day as in its Calendar, and Turkish with one word for one thing.
    @Test func aWordSaysTheSameAsInMacOSAndInTheOtherLines() throws {
        func line(_ lang: Lang, _ key: String) -> String? { Languages.all.first { $0.lang == lang }?.lines[key] }
        #expect(line(.es, "Start") == "Iniciar" && line(.fr, "Go on") == "Reprendre" && line(.ru, "All day") == "Весь день")
        let turkish = try #require(Languages.all.first { $0.lang == .tr }).lines.values.map { $0.lowercased() }
        for (one, other) in [("anımsatıcı", "hatırlatıcı"), ("aygıt", "cihaz")] {
            #expect(turkish.contains { $0.contains(one) } && !turkish.contains { $0.contains(other) }, "\(one), never \(other)")
        }
    }

    @Test func applesMusicIsCalledInASentenceWhatTheMacCallsIt() {
        defer { I18n.shared.use(.en, entries: [:]) }
        for (lang, name) in [(Lang.en, "Music"), (.ja, "ミュージック"), (.ko, "음악"), (.de, "Musik")] {
            I18n.shared.use(lang, folder: AppResources.url("lang"))
            #expect(MusicPlayer.music.appName == name && MusicPlayer.spotify.appName == "Spotify")
        }
    }

    /// Read from macOS' own tables (`InfoPlist.loctable` and `Localizable.loctable` of the panes in
    /// /System/Library/ExtensionKit/Extensions). Focus was "Do Not Disturb" in French, which is one Focus of several.
    @Test func aPageAndAPermissionOfMacOSHaveTheNameMacOSGivesThem() {
        for (lang, key, name) in [("fr", "Focus", "Concentration"), ("es", "Focus", "Modos de concentración"), ("ru", "Focus", "Фокусирование"),
                                  ("ko", "Appearance", "화면 모드"), ("es", "Location", "Localización"), ("de", "Wallpaper", "Hintergrundbild"),
                                  ("ko", "Wallpaper", "배경화면"), ("pt-BR", "Wallpaper", "Imagem de Fundo"), ("tr", "Wallpaper", "Duvar Kâğıdı"),
                                  ("zh-CN", "Wallpaper", "墙纸")] {
            #expect(Languages.all.first { $0.lang.rawValue == lang }?.lines[key] == name, "\(lang)")
        }
    }

    /// Those that come from no tab, so no other test shows them.
    @Test func theAppsOwnPopupsFitInEveryLanguage() {
        Languages.listen()
        let updates = tr("Updates")
        for (title, body) in [
            (tr("Nothing was changed"), tr("config.toml can't be read as it is. Settings says why.")),
            (tr("That folder can't be written to"), ""),
            (tr("The Calendar tab is switched off"), tr("Switch it on in Settings, Tabs.")),
            (tr("The Search key doesn't work"), trf("{} can't be used. Pick another in Settings.", "⌥Space")),
            (tr("The screenshot key doesn't work"), ""),
            (trf("Condu {} is out", "1.10.0"), tr("Install it from Settings, General.")),
            (updates, tr("This is the newest")), (updates, tr("Only once an address for updates is set.")),
            (updates, tr("The update address didn't answer.")),
            (updates, tr("Not signed by Condu's makers: nothing was changed.")),
            (updates, tr("Move Condu to a folder of your own first.")),
        ] {
            Languages.fits(Popup(kind: .message, symbols: ["bell"], title: title, body: body))
        }
        for on in [true, false] {
            Languages.fits(ControlsLogic.micPopup(muted: on))
            Languages.fits(ControlsLogic.capsPopup(on: on))
            Languages.fits(ControlsLogic.wifiPopup(nil, connected: on))
            Languages.fits(ControlsLogic.bluetoothPopup(nil, connected: on, battery: 80))
        }
        Languages.fits(Popup(kind: .word, symbols: ["checkmark"], title: tr("Copied")))
    }
}
