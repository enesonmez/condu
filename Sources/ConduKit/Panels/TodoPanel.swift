// The Todo tab: how many tasks are left for today at the left; at the right a
// line to write one in, and the tasks under it. A day or
// time in the words ("pay rent friday") becomes the task's date. Done ones
// fold away under "3 done". Kept in todos.json.

import AppKit
import ConduCore

final class TodoPanel: Panel {
    private var todos: [Todo] = []
    private var loaded = false
    private var draft = ""
    private var showDone = false
    private var kept: Kept<[Todo]> { Kept("todos.json", gate: host.gate) }

    init(host: PanelHost) {
        super.init(id: .todo, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        todos = kept.load([])
    }

    private func save() {
        keep { [unowned self] in kept.save(todos) }
    }

    override func opened() {
        load()
    }

    override func closed() { keepAgain() }
    override func stop() { keepAgain() }

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        let now = WallClock.minutes(), side = r.w >= 560 ? 150.0 : 108.0
        drawStanding(p, r.cutLeft(side).0, now: now)
        let (top, rest) = r.cutLeft(side + (r.w >= 560 ? 28 : 8)).1.cutTop(32)
        let list = rest.cutTop(6).1

        // The line to write in.
        p.card(top, radius: 16)
        let (addArea, fieldArea) = top.inset(dx: 5, dy: 5).cutRight(22)
        let full = todos.count >= Todos.most
        p.iconButton("plus", in: addArea, Action("todo.add"), active: !draft.trimmingCharacters(in: .whitespaces).isEmpty && !full,
                     size: 11, enabled: !full)
        var field = fieldArea.inset(dx: 9, dy: 2)
        // What Condu understood of the date, while it is being typed.
        if let parsed = Todos.parse(draft, now: now), let due = parsed.due {
            let w = p.tag(DateText.due(due, now: now), rightEdge: field.maxX - 4, midY: field.midY, color: p.accent)
            field = field.cutRight(w + 8).1
        }
        p.field("todo.new", in: field, text: draft,
                placeholder: full ? tr("That is as many tasks as fit.") : tr("Add a task, such as “pay rent friday”"))

        let ordered = Todos.ordered(todos)
        let open = ordered.filter { !$0.done }, done = ordered.filter { $0.done }
        if ordered.isEmpty {
            p.text(tr("Write a task above and press Return."), in: list.cutTop(40).0.cutLeft(14).1, size: 12.5, color: p.subtext, lines: 2,
                   top: true)
            return
        }
        let rowH = 30.0
        let height = Double(open.count) * rowH + (done.isEmpty ? 0 : 28 + (showDone ? Double(done.count) * rowH : 0))
        p.scroll(in: list, contentHeight: height, &scroll) { offset in
            var y = list.y - offset
            func rows(_ todos: [Todo]) {
                for t in todos {
                    if y + rowH > list.y, y < list.maxY { row(p, t, Rect(x: list.x, y: y, w: list.w - 5, h: rowH), now: now) }
                    y += rowH
                }
            }
            rows(open)
            guard !done.isEmpty else { return }
            let head = Rect(x: list.x, y: y + 2, w: list.w - 5, h: 24)
            let label = "\(done.count) \(tr("done"))"
            let lw = p.measure(label, size: 11, weight: .medium).w + 34
            let fold = Rect(x: head.x, y: head.y, w: lw, h: head.h)
            p.hit(fold, Action("todo.fold"))
            p.symbol(showDone ? "chevron.down" : "chevron.right", in: Rect(x: fold.x + 4, y: fold.y, w: 16, h: fold.h), size: 9,
                     color: p.subtext, weight: .semibold)
            p.text(label, in: Rect(x: fold.x + 24, y: fold.y, w: lw - 24, h: fold.h), size: 11, weight: .medium, color: p.subtext)
            if showDone {
                let clear = tr("Clear")
                let cw = p.measure(clear, size: 11, weight: .medium).w + 20
                p.button(clear, in: Rect(x: head.maxX - cw, y: head.y + 1, w: cw, h: 22), Action("todo.clear"), size: 11)
            }
            y += 28
            if showDone { rows(done) }
        }
    }

    /// What is left for today, as a number that can be read from afar, and what is late.
    private func drawStanding(_ p: Painter, _ r: Rect, now: Int) {
        let s = Todos.standing(todos, now: now)
        func foot(_ words: String, _ color: RGBA) {
            p.text(words, in: r.cutBottom(30).0, size: 12, weight: .semibold, color: color, lines: 2)
        }
        if s.late > 0 { foot(trf("{} overdue", s.late), Painter.orange) } else if s.doneToday > 0 { foot(trf("{} done today", s.doneToday), p.subtext) }
        guard s.open > 0 else {
            p.headline(todos.isEmpty ? tr("Nothing to do") : tr("All done"), in: r)
            return
        }
        let h = p.figure(String(s.today > 0 ? s.today : s.open), in: Rect(x: r.x, y: r.y + 4, w: r.w, h: 64), size: 84) + 12
        let label = s.today > 0 ? tr("due today") : tr("to do")
        let lh = p.measure(label, size: 14, weight: .semibold, width: r.w, lines: 2).h
        p.text(label, in: Rect(x: r.x, y: r.y + h, w: r.w, h: lh), size: 14, weight: .semibold, lines: 2, top: true)
        if s.open > s.today, s.today > 0 {
            p.text(trf("{} tasks in all", s.open), in: Rect(x: r.x, y: r.y + h + lh + 3, w: r.w, h: 30), size: 12, color: p.subtext, lines: 2, top: true)
        }
    }

    private func row(_ p: Painter, _ t: Todo, _ r: Rect, now: Int) {
        let toggle = Action("todo.toggle", String(t.id)), delete = Action("todo.delete", String(t.id))
        p.hit(r.inset(dx: 0, dy: 1), toggle, radius: 14)
        let box = Rect(x: r.x + 6, y: r.midY - 9, w: 18, h: 18)
        let late = Todos.overdue(t, now: now)
        if t.done {
            p.circle(box.midX, box.midY, 8.5, p.accent)
            p.symbol("checkmark", in: box, size: 9, color: p.onAccent, weight: .bold)
        } else {
            p.ring(box.midX, box.midY, 7.5, value: 1, late ? Painter.orange : p.subtext.alpha(0.8), width: 2)
        }
        // What takes it away shows while the pointer is on its row.
        let del = Rect(x: r.maxX - 24, y: r.midY - 10, w: 20, h: 20)
        p.hit(del, delete, radius: 10)
        if p.hovered == toggle || p.hovered == delete { p.symbol("xmark", in: del, size: 9, color: p.subtext, weight: .medium) }
        var words = Rect(x: box.maxX + 10, y: r.y, w: del.x - box.maxX - 14, h: r.h)
        if let due = t.due, !t.done {
            let when = DateText.due(due, now: now), w = p.measure(when, size: 12, weight: .semibold, digits: true).w + 1
            let (at, rest) = words.cutRight(w)
            p.text(when, in: at, size: 12, weight: .semibold, color: late ? Painter.orange : p.subtext, align: .right, digits: true)
            words = rest.cutRight(8).1
        }
        if t.done { p.struck(t.text, in: words, size: 13, color: p.subtext) } else { p.text(t.text, in: words, size: 13) }
    }

    private func add() {
        guard todos.count < Todos.most, let parsed = Todos.parse(draft, now: WallClock.minutes()) else { return }
        todos.append(Todo(id: Todos.nextID(todos), text: String(parsed.what.prefix(300)), due: parsed.due, addedMs: DateText.nowMs))
        draft = ""
        scroll.jump(to: 0)
        save()
    }

    override func act(_ action: Action) {
        switch action.id {
        case "todo.add":
            add()
            host.focus("todo.new")
        case "todo.toggle":
            guard let i = todos.firstIndex(where: { String($0.id) == action.arg }) else { return }
            todos[i].done.toggle()
            // Ticked just now: the newest of the done ones.
            todos[i].addedMs = DateText.nowMs
            save()
        case "todo.delete":
            todos.removeAll { String($0.id) == action.arg }
            save()
        case "todo.fold":
            showDone.toggle()
        case "todo.clear":
            todos.removeAll { $0.done }
            showDone = false
            save()
        default: break
        }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        if id == "todo.new" { draft = text }
    }

    override func fieldCommitted(_ id: String, _ text: String) {
        guard id == "todo.new" else { return }
        draft = text
        add()
    }

    override func debugState() -> [String: Any] {
        load()
        return ["open": todos.filter { !$0.done }.count, "done": todos.filter { $0.done }.count,
                "dated": todos.filter { $0.due != nil }.count]
    }
}
