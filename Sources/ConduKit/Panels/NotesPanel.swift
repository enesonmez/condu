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
        keep { [unowned self] in kept.save(Notes.tidied(notes)) }
    }

    override func opened() {
        load()
        notes = notes.filter { !$0.isBlank || $0.id == current }
        if current == nil || !notes.contains(where: { $0.id == current }) { current = notes.first?.id }
        if current == nil { newNote(focus: false) }
    }

    override func closed() {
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
        let (left, rest) = r.cutLeft(min(160, r.w * 0.34))
        let right = rest.cutLeft(10).1

        // The list.
        let (head, list) = left.cutTop(26)
        p.heading(tr("Notes"), in: head.inset(dx: 4, dy: 0))
        let full = notes.filter { !$0.isBlank }.count >= Notes.most
        p.iconButton("plus", in: Rect(x: head.maxX - 24, y: head.y + 1, w: 24, h: 24), Action("note.new"), size: 12, enabled: !full)
        let shown = notes.filter { !$0.isBlank || $0.id == current }
        let rowH = 38.0
        p.scroll(in: list, contentHeight: Double(shown.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for note in shown {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH - 2)
                y += rowH
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                if note.id == current { p.fill(row, p.veil(0.10), radius: 8) }
                p.hit(row, Action("note.open", String(note.id)))
                let words = row.inset(dx: 8, dy: 3)
                let (a, b) = words.cutTop(words.h / 2)
                p.text(note.title, in: a, size: 12, weight: .medium, color: note.isBlank ? p.subtext : nil)
                let second = note.preview.isEmpty ? DateText.dayName(WallClock.today(Date(timeIntervalSince1970: Double(note.atMs) / 1000)),
                                                                     today: WallClock.today()) : note.preview
                p.text(second, in: b, size: 10.5, color: p.subtext)
            }
        }

        // The open note.
        p.card(right)
        guard let id = current, let note = notes.first(where: { $0.id == id }) else {
            p.empty("square.and.pencil", tr("No notes yet"), tr("Press + to write one."), in: right)
            return
        }
        if !note.isBlank {
            p.iconButton("trash", in: Rect(x: right.maxX - 28, y: right.y + 4, w: 24, h: 24), Action("note.delete"), size: 11,
                         color: p.subtext)
        }
        let field = Rect(x: right.x + 12, y: right.y + 10, w: right.w - 24 - 22, h: right.h - 20)
        p.field("note.\(id)", in: field, text: note.text, placeholder: tr("Write something. It is saved by itself."), multiline: true)
    }

    override func act(_ action: Action) {
        switch action.id {
        case "note.new":
            newNote(focus: true)
        case "note.open":
            guard let id = Int(action.arg), notes.contains(where: { $0.id == id }) else { return }
            notes.removeAll { $0.isBlank && $0.id != id }
            current = id
        case "note.delete":
            guard let id = current else { return }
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
        saver.schedule { [weak self] in self?.save() }
    }

    override func debugState() -> [String: Any] {
        load()
        return ["count": notes.filter { !$0.isBlank }.count, "current": current ?? 0, "waiting": saver.waiting]
    }
}
