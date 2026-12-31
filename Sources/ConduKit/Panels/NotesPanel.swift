// The Notes tab: the notes at the left, the open one at the right, ready to
// write in. Whatever is written is saved by itself, in notes.json.

import AppKit
import ConduCore

final class NotesPanel: Panel {
    private var notes: [Note] = []
    /// The note in the editor; one that is still blank is not in the file.
    private var current: Int?
    /// No id is given twice: a deleted note's field, still on the screen, would write into the new one.
    private var nextID = 1
    private var loaded = false
    private let saver = Debounce(0.5)
    /// What is on the screen is in the file.
    private var saved = true
    private var kept: Kept<[Note]> { Kept("notes.json", gate: host.gate) }

    init(host: PanelHost) {
        super.init(id: .notes, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        notes = Notes.tidied(kept.load([]))
        nextID = Notes.nextID(notes)
    }

    private func save() {
        keep { [unowned self] in
            saved = kept.save(Notes.tidied(notes))
            return saved
        }
        host.redraw()
    }

    override func opened() {
        load()
        notes = notes.filter { !$0.isBlank || $0.id == current }
        if current == nil || !notes.contains(where: { $0.id == current }) { current = notes.first?.id }
        if current == nil { newNote(focus: false) }
    }

    override func closed() {
        unask()
        saver.flush()
        keepAgain()
    }

    override func stop() { closed() }

    private func newNote(focus: Bool) {
        // One blank note is enough.
        if let blank = notes.first(where: { $0.isBlank }) {
            current = blank.id
        } else if notes.count < Notes.most {
            notes.insert(Note(id: nextID, text: "", atMs: DateText.nowMs), at: 0)
            current = nextID
            nextID += 1
        }
        if focus, let id = current { host.focus("note.\(id)") }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        let shown = notes.filter { !$0.isBlank || $0.id == current }
        var right = r
        // One note needs no list.
        if shown.count > 1 {
            let wide = r.w >= 560
            let (left, rest) = r.cutLeft(wide ? 178 : 146)
            right = rest.cutLeft(wide ? 26 : 14).1
            drawList(p, left, shown)
        }
        guard let id = current, let note = notes.first(where: { $0.id == id }) else {
            p.quiet(tr("No notes yet"), tr("Press + to write one."), in: right)
            return
        }
        let (foot, top) = right.cutBottom(30)
        p.field("note.\(id)", in: top.cutBottom(4).1, text: note.text, multiline: true, size: 14, style: .titled)
        if note.isBlank {
            // Behind the field, which has no words of its own for an empty text.
            let h = p.headline(tr("New note"), in: top, size: FieldStyle.titleSize, color: p.subtext)
            p.text(tr("Write something. It is saved by itself."), in: top.cutTop(h + 2).1.cutTop(36).0, size: 14, color: p.subtext, lines: 2, top: true)
        } else {
            // (Not beside the title: there the text field would take the clicks, and give way to the question.)
            let bin = Action("note.delete"), row = foot.cutRight(38).1
            if asked(bin) {
                let label = tr("Delete this note?"), size = p.size(of: label, upTo: 12, in: row.w - 28)
                p.button(label, in: row.cutRight(p.measure(label, size: size, weight: .medium).w + 28).0, bin, style: .accent, size: size)
            } else {
                p.iconButton("trash", in: row.cutRight(30).0, bin, size: 13.5, color: p.subtext)
                if saved { p.text(tr("Saved by itself"), in: row.cutRight(34).1, size: 11.5, color: p.subtext) }
            }
        }
        let full = notes.filter { !$0.isBlank }.count >= Notes.most
        p.iconButton("plus", in: Rect(x: foot.maxX - 30, y: foot.y, w: 30, h: 30), Action("note.new"), active: !full, size: 14, enabled: !full)
    }

    private func drawList(_ p: Painter, _ list: Rect, _ shown: [Note]) {
        let rowH = 43.0
        p.scroll(in: list, contentHeight: Double(shown.count) * rowH, &scroll) { offset in
            for (i, note) in shown.enumerated() {
                let row = Rect(x: list.x, y: list.y + Double(i) * rowH - offset, w: list.w - 5, h: rowH - 2)
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                let on = note.id == current
                if on { p.fill(row, p.veil(0.10), radius: 14) }
                p.hit(row, Action("note.open", String(note.id)), radius: 14)
                let (a, b) = row.inset(dx: 11, dy: 4).cutTop(18)
                p.text(note.title, in: a, size: 13, weight: on ? .semibold : .medium, color: note.isBlank ? p.subtext : nil)
                let at = Date(timeIntervalSince1970: Double(note.atMs) / 1000), day = WallClock.today(at), today = WallClock.today()
                let when = DateText.dayName(day, today: today)
                p.text(day == today ? "\(when) \(DateText.time(WallClock.minutes(at)))" : when, in: b, size: 11.5, color: p.subtext, digits: true)
            }
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "note.new":
            unask()
            newNote(focus: true)
        case "note.open":
            guard let id = Int(action.arg), notes.contains(where: { $0.id == id }) else { return }
            unask()
            notes.removeAll { $0.isBlank && $0.id != id }
            current = id
        case "note.delete":
            guard let id = current, meant(action) else { break }
            notes.removeAll { $0.id == id }
            current = notes.first?.id
            if current == nil { newNote(focus: false) }
            saver.cancel()
            save()
        default: break
        }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        guard id.hasPrefix("note."), let n = Int(id.dropFirst(5)), let i = notes.firstIndex(where: { $0.id == n }) else { return }
        guard notes[i].text != text else { return }
        notes[i].text = text
        notes[i].atMs = DateText.nowMs
        // The one being written in is the newest: it goes to the top of the list.
        let note = notes.remove(at: i)
        notes.insert(note, at: 0)
        saved = false
        saver.schedule { [weak self] in self?.save() }
    }

    override func debugState() -> [String: Any] {
        load()
        return ["count": notes.filter { !$0.isBlank }.count, "current": current ?? 0, "waiting": saver.waiting]
    }
}
