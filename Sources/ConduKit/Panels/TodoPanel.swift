// The Todo tab: a line to write a task in, and the tasks under it. A day or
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
        let now = WallClock.minutes()
        let (top, rest) = r.cutTop(32)
        let list = rest.cutTop(8).1

        // The line to write in.
        p.card(top, radius: 10)
        let (addArea, fieldArea) = top.inset(dx: 6, dy: 4).cutRight(24)
        let full = todos.count >= Todos.most
        p.iconButton("plus", in: addArea, Action("todo.add"), active: !draft.trimmingCharacters(in: .whitespaces).isEmpty && !full,
                     size: 11, enabled: !full)
        var field = fieldArea.inset(dx: 6, dy: 3)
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
            p.empty("checkmark.circle", tr("Nothing to do"), tr("Write a task above and press Return."), in: list)
            return
        }
        let rowH = 30.0
        let height = Double(open.count) * rowH + (done.isEmpty ? 0 : 28 + (showDone ? Double(done.count) * rowH : 0))
        p.scroll(in: list, contentHeight: height, &scroll) { offset in
            var y = list.y - offset
            for t in open {
                row(p, t, Rect(x: list.x, y: y, w: list.w - 5, h: rowH), now: now)
                y += rowH
            }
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
            guard showDone else { return }
            for t in done {
                row(p, t, Rect(x: list.x, y: y, w: list.w - 5, h: rowH), now: now)
                y += rowH
            }
        }
    }

    private func row(_ p: Painter, _ t: Todo, _ r: Rect, now: Int) {
        let id = String(t.id)
        p.hit(r.inset(dx: 0, dy: 1), Action("todo.toggle", id))
        let box = Rect(x: r.x + 6, y: r.midY - 9, w: 18, h: 18)
        if t.done {
            p.circle(box.midX, box.midY, 8, p.accent.alpha(0.55))
            p.symbol("checkmark", in: box, size: 9, color: p.onAccent, weight: .bold)
        } else {
            p.ring(box.midX, box.midY, 7.5, value: 1, p.subtext.alpha(0.8), width: 1.5)
        }
        let del = Rect(x: r.maxX - 24, y: r.midY - 11, w: 22, h: 22)
        p.iconButton("xmark", in: del, Action("todo.delete", id), size: 8.5, color: p.subtext.alpha(0.8))
        var words = Rect(x: box.maxX + 8, y: r.y, w: del.x - box.maxX - 12, h: r.h)
        if let due = t.due, !t.done {
            let late = Todos.overdue(t, now: now)
            let w = p.tag(DateText.due(due, now: now), rightEdge: words.maxX, midY: r.midY, color: late ? Painter.red : p.subtext)
            words = words.cutRight(w + 8).1
        }
        if t.done { p.struck(t.text, in: words, size: 12.5, color: p.subtext) } else { p.text(t.text, in: words, size: 12.5) }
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
