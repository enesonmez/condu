// The Tools tab: screenshots at the left, the file converter at the right.
//
// Screenshots are taken by macOS' own tool (`ScreenSource`), through a
// button here or the screenshot key, and handed to the screenshots folder
// under a name nothing has yet (`ToolsJobs`). macOS lets the tool see other
// apps' windows only with the Screen Recording permission, so before each
// picture its state is looked up without asking. Only the user's click or
// key may bring up macOS' question (`request`); opening the tab never does,
// and nothing about the permission is kept. Without it no picture is taken
// and the tile says how to allow it.
//
// The converter is driven by `ConvertWork` (ConduCore): files come in by a
// drop or macOS' file window (`FilePicker`), a chip starts a job, and the
// job runs in the background through `Converter`. The original is only
// read and nothing is ever overwritten; when the folder beside the original
// can't be written to, the tab offers to pick another one.
//
// What it holds while closed: nothing but the converter's state. The small
// pictures of the last screenshots are read when the tab opens and dropped
// when it closes; a job that runs goes on while the island is closed, and a
// popup says when it is done.

import AppKit
import ConduCore

final class ToolsPanel: Panel {
    // MARK: Screenshots

    private var thumbs: [ShotThumb] = []
    private var shooting = false
    /// A look after the user's click or key found the permission missing; it
    /// stays until a later look finds it given.
    private var permissionNote = false
    /// The tab is the one on view in the open island.
    private var onView = false
    /// Counts the readings of the folder: one that comes back after a newer one, or after the tab closed, is dropped.
    private var looks = 0

    // MARK: The converter

    private var convert = ConvertWork()
    private var stopFlag: StopFlag?
    /// The folder the user chose for these files' results, when the one beside them can't be written to.
    private var chosen: URL?
    /// Whether LibreOffice is there, as of when the tab opened or files came in: not asked at every draw.
    private var office = false

    static let libreOffice = URL(string: "https://www.libreoffice.org/download/")!

    init(host: PanelHost) {
        super.init(id: .tools, host: host)
    }

    /// Where screenshots go (`[screenshots] folder`). A test's Condu, with a data folder of its own, keeps
    /// them in that folder and never in the user's Pictures.
    private var shotFolder: URL {
        let usual = FileGate.resolved(host.gate.dataDir).path == FileGate.resolved(FileGate.defaultDataDir()).path
        return Tools.shotFolder(host.config.screenshots.folder, home: host.gate.home, dataDir: host.gate.dataDir, usualData: usual)
    }

    // MARK: Opening and closing

    override func start() {
        // What a job left behind when the app quit in its middle (only folders a day old: another Condu may be at work).
        let gate = host.gate
        host.services.work.run { gate.sweepWork() }
    }

    override func opened() {
        onView = true
        office = host.services.converter(host.gate).hasOffice
        // Only a look: this never brings up macOS' question.
        if permissionNote, host.services.screen.permission == .allowed { permissionNote = false }
        lookAtShots()
    }

    override func closed() {
        onView = false
        thumbs = []
        looks += 1
        convert.forgetTrouble()
    }

    override func stop() {
        stopFlag?.set()
    }

    /// Reads the newest screenshots small, in the background.
    private func lookAtShots() {
        looks += 1
        let look = looks
        let folder = shotFolder, work = host.services.work
        work.run { [weak self] in
            let found = ToolsJobs.newest(in: folder)
            work.main {
                guard let self = self, self.onView, self.looks == look else { return }
                self.thumbs = found
                self.host.redraw()
            }
        }
    }

    // MARK: Taking a screenshot

    /// The screenshot key: the same as the tab's button.
    func shoot(_ mode: ShotMode) {
        take(mode, byKey: true)
    }

    private func take(_ mode: ShotMode, byKey: Bool) {
        // One at a time: the picker is up, or the picture is being handed over.
        guard !shooting else { return }
        let screen = host.services.screen
        if screen.permission != .allowed {
            // This is the user's click or key: macOS may ask now (it does so once).
            screen.request()
            guard screen.permission == .allowed else {
                permissionNote = true
                // Pressed while the tab isn't on view: the note has to be seen.
                if byKey, !onView { host.switchTo(.tools) }
                host.redraw()
                return
            }
        }
        permissionNote = false
        shooting = true
        // The island would be in the picture, closed as well as open, and in the way of the picker.
        host.hide(true)
        let gate = host.gate, work = host.services.work, folder = shotFolder, display = host.display
        let settings = host.config.screenshots
        work.run { [weak self, weak host = host] in
            // The island takes a moment to go.
            work.pause(0.4)
            let outcome = ToolsJobs.shoot(mode, display: display, sound: settings.sound, copy: settings.copy, into: folder, gate: gate,
                                          screen: screen)
            work.main {
                // (Also when the tab was switched off meanwhile.)
                host?.hide(false)
                self?.shot(outcome)
            }
        }
    }

    private func shot(_ outcome: ShotOutcome) {
        shooting = false
        switch outcome {
        case .cancelled:
            break
        case .failed(let why):
            host.show(Popup(kind: .message, symbols: ["camera.viewfinder", "camera"], title: tr("No screenshot"), body: why, canWait: true,
                            key: "screenshot"))
        case .taken(let url, let png):
            if let png = png { host.services.pasteboard.write(PasteboardContent(png: png)) }
            host.show(Popup(kind: .message, symbols: ["camera.viewfinder", "camera"], title: tr("Screenshot taken"), body: url.lastPathComponent,
                            key: "screenshot"))
            if onView { lookAtShots() }
        }
        host.redraw()
    }

    /// Shows the screenshots folder in the Finder.
    private func showFolder() {
        let folder = shotFolder
        let files = host.services.files
        // The folder is made when the first picture is handed to it (`FileGate.deliver`); the gate has no
        // call for making an empty folder in one of the user's places, so none is made just to show it:
        // the folder it would be in is shown instead.
        if files.exists(folder.path) {
            host.open(folder)
        } else if files.exists(folder.deletingLastPathComponent().path) {
            host.open(folder.deletingLastPathComponent())
        }
    }

    // MARK: Converting

    private func takeFiles(_ paths: [String]) {
        guard !paths.isEmpty else { return }
        // (It may have been installed since.)
        office = host.services.converter(host.gate).hasOffice
        convert.take(paths)
        // New files: a folder chosen for the ones before isn't theirs.
        if convert.trouble == nil { chosen = nil }
        host.redraw()
    }

    private func chooseFiles() {
        host.services.picker.chooseFiles(endings: Tools.endings) { [weak self] urls in
            self?.takeFiles(urls.map(\.path))
        }
    }

    private func start(_ to: ConvertTo) {
        guard case .ready(let kind, let files) = convert.state, let job = convert.start(to) else { return }
        let stop = StopFlag()
        stopFlag = stop
        // Taken here, on the main thread: the services have no lock.
        let converter = host.services.converter(host.gate), work = host.services.work, into = chosen
        host.redraw()
        work.run { [weak self] in
            let outcome = converter.convert(files, kind: kind, to: to, into: into, stop: stop) { part in
                work.main { self?.moved(job, part) }
            }
            work.main { self?.ended(job, outcome) }
        }
    }

    private func moved(_ job: Int, _ part: Double) {
        let changed = convert.progress(job: job, part)
        if changed, onView { host.redraw() }
    }

    private func ended(_ job: Int, _ outcome: ConvertOutcome) {
        guard let how = convert.finished(job: job, outcome) else { return }
        stopFlag = nil
        // Seen in the tile when it is on view; otherwise said once the island can show it.
        let wait = !onView
        let symbols = ["arrow.triangle.2.circlepath", "arrow.2.circlepath"]
        switch how {
        case .converted:
            host.show(Popup(kind: .message, symbols: symbols, title: tr("Converted"), body: Tools.madeText(outcome.made), canWait: wait, key: "convert"))
        case .partly:
            host.show(Popup(kind: .message, symbols: symbols, title: tr("Not all converted"), body: Tools.madeText(outcome.made), canWait: wait,
                            key: "convert"))
        case .failed:
            host.show(Popup(kind: .message, symbols: symbols, title: tr("Not converted"), body: outcome.why.isEmpty ? Tools.Why.failed : outcome.why,
                            canWait: wait, key: "convert"))
        case .stopped:
            break
        }
        host.redraw()
    }

    // MARK: Files coming in and going out

    override func accepts(_ urls: [URL]) -> Bool {
        // The island asks only the tab in front (`dragEntered`); behind it the File shelf takes them.
        urls.contains { $0.isFileURL && Tools.kind(of: $0.path) != nil }
    }

    override func dropped(_ urls: [URL]) {
        takeFiles(urls.filter(\.isFileURL).map(\.path))
    }

    override func dragItems(_ action: Action) -> [NSPasteboardWriting] {
        guard action.id == "tools.shot", let i = Int(action.arg), thumbs.indices.contains(i) else { return [] }
        return [thumbs[i].url as NSURL]
    }

    // MARK: What happens

    override func act(_ action: Action) {
        switch action.id {
        case "tools.area": take(.area, byKey: false)
        case "tools.screen": take(.screen, byKey: false)
        case "tools.folder": showFolder()
        case "tools.allow":
            if let url = URL(string: SystemSettings.Page.screenRecording.rawValue) { host.open(url) }
        case "tools.shot":
            guard let i = Int(action.arg), thumbs.indices.contains(i) else { return }
            host.open(thumbs[i].url)
        case "tools.choose": chooseFiles()
        case "tools.to":
            guard let to = ConvertTo(rawValue: action.arg) else { return }
            start(to)
        case "tools.office": host.open(ToolsPanel.libreOffice)
        case "tools.where":
            host.services.picker.chooseFolder { [weak self] url in
                guard let self = self, let url = url else { return }
                self.chosen = url
                self.host.redraw()
            }
        case "tools.cancel":
            stopFlag?.set()
            host.redraw()
        case "tools.show":
            guard case .done(let outcome) = convert.state, let first = outcome.made.first else { return }
            host.reveal(URL(fileURLWithPath: first))
        case "tools.clear":
            convert.clear()
            if !convert.isRunning { chosen = nil }
            host.redraw()
        default:
            return
        }
    }

    // MARK: Drawing

    private static let gap = 8.0
    private static let headH = 28.0
    private static let buttonH = 30.0
    private static let chipH = 28.0

    override func draw(_ p: Painter, _ r: Rect) {
        let wide = r.w >= 560
        let (left, rest) = r.cutLeft(wide ? 262 : 204)
        drawShots(p, left)
        drawConvert(p, rest.cutLeft(wide ? 30 : 18).1)
    }

    private func drawShots(_ p: Painter, _ r: Rect) {
        let (head, body) = r.cutTop(ToolsPanel.headH)
        let (folder, afterFolder) = head.cutRight(26)
        p.iconButton("folder", in: folder.centred(w: 26, h: 26), Action("tools.folder"), size: 13, color: p.subtext, says: tr("The screenshots' folder"))
        let key = Hotkeys.shown(host.config.screenshots.hotkey), keyW = key.isEmpty ? 0 : p.measure(key, size: 12, weight: .semibold).w + 4
        let (keyR, title) = afterFolder.cutRight(4).1.cutRight(keyW)
        p.text(key, in: keyR, size: 12, weight: .semibold, color: p.subtext, align: .right)
        p.headline(tr("Screenshot"), in: title.cutRight(6).1, size: 21)

        let gap = ToolsPanel.gap
        let (buttons, under) = body.cutTop(8).1.cutTop(40)
        for (cell, word, id, sign) in zip(buttons.columns(2, gap: gap), [("Area", "tools.area", "rectangle.dashed"), ("Screen", "tools.screen", "display")]).map({ ($0, tr($1.0), $1.1, $1.2) }) {
            p.button(word, in: cell, Action(id), symbol: sign, size: 13, enabled: !shooting)
        }
        if permissionNote {
            drawPermission(p, under.cutTop(10).1)
            return
        }
        guard !thumbs.isEmpty else {
            p.text(tr("The last ones show here"), in: under.cutTop(12).1.cutTop(32).0, size: 12, color: p.subtext, lines: 2, top: true)
            return
        }
        let (row, above) = under.cutBottom(60)
        p.text(tr("Latest"), in: above.cutBottom(24).0.cutTop(16).0, size: 12, weight: .medium, color: p.subtext)
        for (i, (thumb, cell)) in zip(thumbs, row.columns(ToolsJobs.shown, gap: gap)).enumerated() {
            p.image(thumb.image, in: cell, radius: 12)
            p.hit(cell, Action("tools.shot", String(i)), radius: 12, draggable: true)
        }
    }

    /// No picture without the permission: what to do about it.
    private func drawPermission(_ p: Painter, _ r: Rect) {
        let label = tr("Open System Settings…")
        let bw = min(r.w, p.measure(label, size: 11, weight: .medium).w + 24)
        let (button, text) = r.cutBottom(26)
        p.text(tr("Allow Condu to record the screen in System Settings. If it is on already, take Condu out of the list with “−” and press Area again."),
               in: text.cutBottom(8).1, size: 11, color: Painter.orange, lines: 6, top: true)
        p.button(label, in: Rect(x: button.x, y: button.y, w: bw, h: button.h), Action("tools.allow"), style: .accent, size: 11)
    }

    private func drawConvert(_ p: Painter, _ r: Rect) {
        switch convert.state {
        case .empty: drawEmpty(p, r)
        case .ready(let kind, let files): drawReady(p, r, kind, files)
        case .running(_, let to, let part, let kind, let files): drawRunning(p, r, to, part, kind, files)
        case .done(let outcome): drawDone(p, r, outcome)
        }
    }

    /// What it is about, large, with what puts it away. Gives back where it ends.
    private func headed(_ p: Painter, _ r: Rect, _ title: String) -> Double {
        let (corner, words) = r.cutRight(30)
        p.iconButton("xmark", in: Rect(x: corner.maxX - 24, y: r.y + 2, w: 24, h: 24), Action("tools.clear"), size: 10, color: p.subtext)
        return r.y + p.headline(title, in: words, size: 26)
    }

    /// The line under the name: two lines at most; gives back where it ends.
    @discardableResult
    private func hint(_ p: Painter, _ s: String, x: Double, y: Double, w: Double, bad: Bool) -> Double {
        let h = p.measure(s, size: 12.5, width: w, lines: 2).h
        p.text(s, in: Rect(x: x, y: y, w: w, h: h), size: 12.5, color: bad ? Painter.orange : p.subtext, lines: 2, top: true)
        return y + h
    }

    private func drawEmpty(_ p: Painter, _ r: Rect) {
        let (head, below) = r.cutTop(ToolsPanel.headH)
        p.headline(tr("Convert files"), in: head, size: 21)
        let box = below.cutTop(8).1
        p.dashed(box, radius: 22, filesHeld ? p.accent : p.subtext.alpha(0.55))
        let said = convert.trouble ?? tr("Drop pictures, videos or documents here"), room = box.inset(dx: 16, dy: 0)
        let h = p.measure(said, size: 12.5, width: room.w, lines: 3).h
        var y = box.midY - (28 + h + 12 + ToolsPanel.buttonH) / 2
        p.symbol(["arrow.down.doc", "doc"], in: Rect(x: room.x, y: y, w: room.w, h: 24), size: 21, color: filesHeld ? p.accent : p.subtext)
        y += 28
        p.text(said, in: Rect(x: room.x, y: y, w: room.w, h: h), size: 12.5, color: convert.trouble == nil ? p.subtext : Painter.orange,
               align: .centre, lines: 3, top: true)
        let label = tr("Choose files"), w = min(room.w, p.measure(label, size: 12, weight: .medium).w + 32)
        p.button(label, in: Rect(x: box.midX - w / 2, y: y + h + 12, w: w, h: ToolsPanel.buttonH), Action("tools.choose"))
    }

    private func drawReady(_ p: Painter, _ r: Rect, _ kind: FileKind, _ files: [String]) {
        let top = headed(p, r, Tools.called(kind, files))
        let missing = kind.needsOffice && !office
        let said: String
        if let trouble = convert.trouble, chosen == nil {
            said = trouble
        } else if let folder = chosen {
            said = trf("Into {}", folder.lastPathComponent)
        } else if missing {
            said = Tools.Why.needsOffice
        } else if kind == .picture, files.count > 1 {
            said = tr("Make them… (one PDF for all)")
        } else {
            said = tr("Make it…")
        }
        let end = hint(p, said, x: r.x, y: top + 2, w: r.w, bad: convert.trouble != nil && chosen == nil)

        // The chips, wrapping onto the next row when they don't fit.
        var chips: [(label: String, action: Action, enabled: Bool, strong: Bool)] = Tools.offers(kind, files, office: office).map {
            (Tools.label($0), Action("tools.to", $0.rawValue), !Tools.unavailable.contains($0), false)
        }
        if missing { chips.append((tr("Get LibreOffice"), Action("tools.office"), true, false)) }
        if convert.needsFolder { chips.append((tr("Choose a folder…"), Action("tools.where"), true, true)) }
        let h = ToolsPanel.chipH, gap = 6.0
        var x = r.x, y = end + 10
        for chip in chips {
            let w = min(r.w, p.measure(chip.label, size: 11.5, weight: .medium).w + 22)
            if x + w > r.maxX + 0.5 {
                x = r.x
                y += h + gap
            }
            // (No more than fits: with the widest labels there are three rows at most.)
            guard y + h <= r.maxY + 0.5 else { break }
            let rect = Rect(x: x, y: y, w: w, h: h)
            if chip.enabled {
                p.fill(rect, chip.strong ? p.accent : p.veil(0.10), radius: h / 2)
                p.hit(rect, chip.action, radius: h / 2)
                p.text(chip.label, in: rect.inset(dx: 8, dy: 0), size: 11.5, weight: .medium, color: chip.strong ? p.onAccent : p.text,
                       align: .centre)
            } else {
                // macOS can't make it: shown, so it isn't looked for, but it can't be pressed.
                p.fill(rect, p.veil(0.04), radius: h / 2)
                p.text(chip.label, in: rect.inset(dx: 8, dy: 0), size: 11.5, weight: .medium, color: p.subtext.alpha(0.5), align: .centre)
            }
            x += w + gap
        }
    }

    private func drawRunning(_ p: Painter, _ r: Rect, _ to: ConvertTo, _ part: Double, _ kind: FileKind, _ files: [String]) {
        p.edge(part)
        let (foot, top) = r.cutBottom(ToolsPanel.buttonH)
        let h = p.figure("\(Int((part * 100).rounded(.down)))%", in: Rect(x: r.x, y: r.y + 4, w: r.w, h: 46), size: 64, color: p.accent, digits: true) + 14
        let name = Tools.called(kind, files), nameH = p.measure(name, size: 13.5, weight: .semibold, width: r.w, lines: 2).h
        p.text(name, in: top.cutTop(h).1.cutTop(nameH).0, size: 13.5, weight: .semibold, lines: 2, top: true)
        hint(p, convert.trouble ?? trf("To {}", Tools.label(to)), x: r.x, y: r.y + h + nameH + 2, w: r.w, bad: convert.trouble != nil)
        let label = tr("Cancel"), w = min(foot.w, p.measure(label, size: 12, weight: .medium).w + 32)
        p.button(label, in: foot.cutLeft(w).0, Action("tools.cancel"), enabled: stopFlag?.isSet != true)
    }

    private func drawDone(_ p: Painter, _ r: Rect, _ outcome: ConvertOutcome) {
        let top = headed(p, r, Tools.madeText(outcome.made))
        hint(p, convert.trouble ?? Tools.restText(outcome), x: r.x, y: top + 2, w: r.w, bad: convert.trouble != nil || !outcome.failed.isEmpty)
        let foot = r.cutBottom(ToolsPanel.buttonH).0
        let words = [tr("Show it"), tr("More files")]
        let size = p.size(of: words.joined(), upTo: 12, in: foot.w - 42 - 26 - 6)
        let (show, more) = foot.cutLeft(p.measure(words[0], size: size, weight: .medium).w + 42)
        p.button(words[0], in: show, Action("tools.show"), style: .accent, symbol: "folder", size: size)
        p.button(words[1], in: more.cutLeft(6).1.cutLeft(p.measure(words[1], size: size, weight: .medium).w + 26).0, Action("tools.choose"), size: size)
    }

    // MARK: For the tests

    override func debugState() -> [String: Any] {
        var out: [String: Any] = ["shots": thumbs.count, "shooting": shooting, "note": permissionNote,
                                  "permission": host.services.screen.permission.rawValue, "needsFolder": convert.needsFolder,
                                  "folderChosen": chosen != nil]
        if let t = convert.trouble { out["trouble"] = t }
        switch convert.state {
        case .empty:
            out["state"] = "empty"
        case .ready(let kind, let files):
            out["state"] = "ready"
            out["kind"] = kind.rawValue
            out["files"] = files.count
            out["offers"] = Tools.offers(kind, files, office: office).map { Tools.label($0) }
        case .running(_, let to, let part, let kind, let files):
            out["state"] = "running"
            out["kind"] = kind.rawValue
            out["files"] = files.count
            out["to"] = Tools.label(to)
            out["part"] = part
        case .done(let outcome):
            out["state"] = "done"
            out["made"] = outcome.made.count
            out["failed"] = outcome.failed.count
            // The names of what the user just made, which the tile shows too (made-up names in tests).
            out["madeNames"] = outcome.made.map { ($0 as NSString).lastPathComponent }
        }
        return out
    }
}
