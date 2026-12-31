// The Task Manager tab: how busy the processors are, large and as a graph, with
// memory, disks and network under it, and the apps that use the most, by memory or processor, with a
// box to find one. An app of your own can be ended from here: it is asked to
// quit first, as its own Quit would, and forced only if you say so again.
// The Mac is measured once a second while the tab is open, never otherwise.

import AppKit
import ConduCore

final class TaskPanel: Panel {
    private var rows: [TaskRow] = []
    private var before: [ProcID: UInt64] = [:]
    private var last: SystemSample?
    private var cpu = History()
    private var cpuNow = 0.0, memoryShare = 0.0, diskRate: UInt64 = 0, netRate: UInt64 = 0
    private var measured = false
    private var measuring = false
    /// Counts the looks: one that comes back after the tab closed is dropped, not taken as the last one.
    private var looks = 0
    private var timer: Timer?
    private var find = ""
    private var end = EndState.idle
    private var endable: Set<String> = []
    private var icons: [String: NSImage] = [:]
    private var source: ProcessSource { host.services.processes }

    init(host: PanelHost) {
        super.init(id: .taskmgr, host: host)
    }

    // MARK: Measuring, only while open

    override func opened() {
        find = ""
        end = .idle
        scroll.jump(to: 0)
        begin()
    }

    /// The first look, once the island stands at its size (the timer's, and the tests'). Taken while it opened, the
    /// first numbers were about the opening itself: Condu's own row read 2.4 to 2.8% and then 1% (docs/footprint.md).
    func begin() {
        timer?.invalidate()
        guard !host.moving else {
            timer = Timer.main(TaskLogic.islandWait, repeats: false) { [weak self] _ in self?.begin() }
            return
        }
        measure()
        arm(TaskLogic.firstSample)
    }

    override func closed() {
        timer?.invalidate()
        timer = nil
        // The graph starts anew next time; nothing of the Mac is held meanwhile.
        rows = []
        sorted = nil
        before = [:]
        last = nil
        icons = [:]
        measured = false
        cpu = History()
        end = .idle
        looks += 1
        measuring = false
    }

    private func arm(_ after: Double) {
        timer?.invalidate()
        timer = Timer.main(after, repeats: false, tolerance: 0.1) { [weak self] _ in
            guard let self = self else { return }
            self.measure()
            self.arm(TaskLogic.sampleEvery)
        }
    }

    /// One look at the Mac (the timer's, and the tests').
    func measure() {
        guard !measuring else { return }
        measuring = true
        let look = looks
        let source = self.source, work = host.services.work, last = self.last, before = self.before
        work.run { [weak self] in
            let sample = source.sample(after: last)
            let rows = last.flatMap { l in
                sample.atNs > l.atNs ? TaskLogic.group(before: before, now: sample.procs, elapsedNs: sample.atNs - l.atNs, cpus: sample.cpus, names: sample.names) : nil
            }
            let used = Dictionary(sample.procs.map { ($0.id, $0.cpuNs) }, uniquingKeysWith: { a, _ in a })
            work.main {
                guard let self = self, self.looks == look else { return }
                self.measuring = false
                self.take(sample, rows, used)
            }
        }
    }

    /// (What the processes add up to is worked out in the background: a list that glides meanwhile lost a frame to it.)
    private func take(_ s: SystemSample, _ grouped: [TaskRow]?, _ used: [ProcID: UInt64]) {
        defer { last = s }
        if let l = last, let grouped = grouped {
            let elapsed = s.atNs - l.atNs
            let all = TaskLogic.delta(l.cpuAll, s.cpuAll)
            cpuNow = all > 0 ? min(100, Double(TaskLogic.delta(l.cpuBusy, s.cpuBusy)) * 100 / Double(all)) : 0
            memoryShare = s.memoryAll > 0 ? Double(s.memoryUsed) * 100 / Double(s.memoryAll) : 0
            diskRate = UInt64(Double(TaskLogic.delta(l.diskBytes, s.diskBytes)) * 1e9 / Double(elapsed))
            netRate = UInt64(Double(TaskLogic.delta(l.netBytes, s.netBytes)) * 1e9 / Double(elapsed))
            cpu.push(cpuNow)
            rows = grouped
            measured = true
        }
        before = used
        endable = Set(rows.filter { $0.isApp && s.endable.contains($0.key) }.map { $0.key })
        // The flow of ending an app goes on with every look.
        end = end.step(.tick, nowMs: nowMs)
        if case .confirm = end {} else if let key = end.target, !source.alive(key) {
            end = end.step(.allExited, nowMs: nowMs)
        }
        host.redraw()
    }

    /// The rows in the order shown, sorted once for a look, an order and what was typed: not at every draw.
    private var sorted: (rows: [TaskRow], of: [TaskRow], by: SortBy, find: String)?
    private var shown: [TaskRow] {
        let by = host.config.taskmgr.sort
        if let have = sorted, have.by == by, have.find == find, have.of == rows { return have.rows }
        let made = find.trimmingCharacters(in: .whitespaces).isEmpty ? TaskLogic.top(rows, by: by) : TaskLogic.find(rows, find)
        sorted = (made, rows, by, find)
        return made
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        let wide = r.w >= 560
        let (side, rest) = r.cutLeft(wide ? 196 : 140)
        drawMac(p, side)
        let (head, list) = rest.cutLeft(wide ? 28 : 14).1.cutTop(28)
        drawHead(p, head)
        drawList(p, list.cutTop(4).1)
    }

    /// The Mac as a whole.
    private func drawMac(_ p: Painter, _ r: Rect) {
        let h = p.figure(measured ? "\(Int(cpuNow.rounded()))%" : "–", in: Rect(x: r.x, y: r.y + 4, w: r.w, h: 40), size: 54, digits: true) + 10
        let (label, below) = r.cutTop(h).1.cutTop(18)
        p.text(tr("CPU"), in: label, size: 13, weight: .medium, color: p.subtext)
        let (foot, middle) = below.cutBottom(62)
        let points = cpu.points(floor: 100), g = middle.cutTop(6).1.cutBottom(8).1
        if points.count > 1 {
            let step = g.w / Double(points.count - 1)
            let line = points.enumerated().map { (x: g.x + Double($0.offset) * step, y: g.maxY - 1 - clamp($0.element, 0, 1) * (g.h - 2)) }
            p.clip(g) { p.polyline(line, p.accent, width: 1.8, fillBelow: g.maxY) }
        }
        for (row, (name, value, share)) in zip(foot.rows(3, gap: 0), [
            (tr("Memory"), "\(Int(memoryShare.rounded()))%", memoryShare / 100), (tr("Disk"), TaskLogic.rateText(diskRate), nil), (tr("Network"), TaskLogic.rateText(netRate), nil),
        ] as [(String, String, Double?)]) {
            let value = measured ? value : "–"
            let nameW = p.measure(name, size: 12, weight: .medium).w, valueW = p.measure(value, size: 12, weight: .semibold, digits: true).w + 1
            p.text(name, in: row.cutLeft(min(row.w - valueW - 4, nameW + 1)).0, size: 12, weight: .medium, color: p.subtext)
            p.text(value, in: row.cutRight(valueW).0, size: 12, weight: .semibold, align: .right, digits: true)
            let room = row.w - nameW - 38 - 16
            if let share = share, room > 12 { p.progress(in: Rect(x: row.x + nameW + 8, y: row.midY - 2, w: room, h: 4), value: share) }
        }
    }

    private func drawHead(_ p: Painter, _ r: Rect) {
        // The columns' names sort by them.
        let names = [(tr("CPU"), SortBy.cpu), (tr("Memory"), SortBy.memory)]
        let size = p.size(of: names.map(\.0).joined(), upTo: 12, in: r.w * 0.5 - 28, weight: .semibold)
        var x = r.maxX
        for (label, by) in names.reversed() {
            let on = host.config.taskmgr.sort == by
            let w = p.measure(label, size: size, weight: .semibold).w + 14
            let cell = Rect(x: x - w, y: r.y + 2, w: w, h: r.h - 4)
            p.hit(cell, Action("task.sort", by.rawValue), radius: 12)
            p.text(label, in: cell, size: size, weight: on ? .semibold : .medium, color: on ? p.accent : p.subtext, align: .centre)
            x -= w
        }
        p.symbol("magnifyingglass", in: Rect(x: r.x + 1, y: r.y, w: 18, h: r.h), size: 13, color: find.isEmpty ? p.subtext : p.accent, weight: .medium)
        p.field("task.find", in: Rect(x: r.x + 28, y: r.midY - 9, w: x - r.x - 34, h: 18), text: find, placeholder: tr("Find an app"), size: 13)
    }

    private func drawList(_ p: Painter, _ r: Rect) {
        guard measured else {
            p.quiet("", tr("Measuring…"), in: r)
            return
        }
        let list = shown
        guard !list.isEmpty else {
            p.quiet("", tr("No app matches"), in: r)
            return
        }
        let rowH = 29.0
        // The bar says what the list is sorted by: the processor, or the memory beside the one that has the most.
        let most = host.config.taskmgr.sort == .memory ? Double(list.map(\.memory).max() ?? 0) : 0
        p.scroll(in: r, contentHeight: Double(list.count) * rowH, &scroll) { offset in
            for (i, row) in list.enumerated() {
                let line = Rect(x: r.x, y: r.y + Double(i) * rowH - offset, w: r.w - 6, h: rowH)
                guard line.maxY > r.y, line.y < r.maxY else { continue }
                drawRow(p, line, row, most: most)
            }
        }
    }

    private func drawRow(_ p: Painter, _ r: Rect, _ row: TaskRow, most: Double) {
        let spot = Rect(x: r.x, y: r.midY - 10, w: 20, h: 20)
        if let image = icon(row) { p.image(image, in: spot, fit: true) } else {
            p.symbol(row.isApp ? ["app.fill", "app"] : ["gearshape", "gear"], in: spot, size: 13, color: p.subtext)
        }
        let words = r.cutLeft(30).1
        if end.target == row.key {
            drawEnding(p, words, row)
            return
        }
        let (endR, rest) = words.cutRight(24)
        let (memR, rest2) = rest.cutRight(62)
        let (cpuR, rest3) = rest2.cutRight(46)
        let hot = row.cpu >= 50
        p.text(row.cpu < 0.05 ? "0%" : String(format: row.cpu < 10 ? "%.1f%%" : "%.0f%%", row.cpu), in: cpuR, size: 12.5, weight: .semibold,
               color: hot ? Painter.orange : p.text, align: .right, digits: true)
        p.text(TaskLogic.memoryText(row.memory), in: memR, size: 12, color: p.subtext, align: .right, digits: true)
        if endable.contains(row.key) {
            p.iconButton("xmark", in: Rect(x: endR.maxX - 20, y: r.midY - 10, w: 20, h: 20), Action("task.end", row.key), size: 9, color: p.subtext)
        }
        var name = rest3
        // (In a narrow island the names need the room.)
        if r.w >= 340 {
            let (bar, left) = rest3.cutRight(64)
            p.progress(in: Rect(x: bar.x, y: bar.midY - 2, w: bar.w, h: 4), value: most > 0 ? Double(row.memory) / most : row.cpu / 100,
                       color: most == 0 && hot ? Painter.orange : nil)
            name = left
        }
        p.text(row.name, in: name.cutRight(8).1, size: 13, weight: .medium)
    }

    /// The row of the app being ended: what is asked, and the buttons.
    private func drawEnding(_ p: Painter, _ r: Rect, _ row: TaskRow) {
        func pill(_ label: String, _ action: String?, _ x: inout Double, danger: Bool) {
            let w = p.measure(label, size: 12, weight: .semibold).w + 24
            let b = Rect(x: x - w, y: r.midY - 12, w: w, h: 24)
            if let action = action {
                p.fill(b, danger ? Painter.red : p.veil(0.10), radius: b.h / 2)
                p.hit(b, Action(action), radius: b.h / 2)
                p.text(label, in: b, size: 12, weight: .semibold, color: danger ? .white : p.text, align: .centre)
            } else {
                p.text(label, in: b, size: 12, weight: .semibold, color: p.subtext, align: .centre)
            }
            x -= w + 5
        }
        var x = r.maxX
        switch end {
        case .confirm:
            pill(tr("End"), "task.confirm", &x, danger: true)
            pill(tr("Cancel"), "task.cancel", &x, danger: false)
        case .closing:
            pill(tr("Closing…"), nil, &x, danger: false)
        case .offerForce:
            pill(tr("Force end"), "task.force", &x, danger: true)
            pill(tr("Cancel"), "task.cancel", &x, danger: false)
        case .idle, .done: break
        }
        p.text(row.name, in: Rect(x: r.x, y: r.y, w: max(0, x - r.x - 4), h: r.h), size: 13, weight: .medium)
    }

    private func icon(_ row: TaskRow) -> NSImage? {
        guard row.isApp else { return nil }
        if let have = icons[row.key] { return have }
        guard icons.count < 200, let image = host.services.files.icon(row.key) else { return nil }
        icons[row.key] = image
        return image
    }

    // MARK: What happens

    override func act(_ action: Action) {
        switch action.id {
        case "task.sort":
            guard SortBy(rawValue: action.arg) != nil else { return }
            host.setConfig(table: "taskmgr", key: "sort", value: ConfigEdit.literal(action.arg))
            scroll.jump(to: 0)
        case "task.end":
            // Only what could be ended a moment ago: never a row that has no button.
            guard endable.contains(action.arg) else { return }
            end = end.step(.request(action.arg), nowMs: nowMs)
        case "task.cancel": end = end.step(.cancel, nowMs: nowMs)
        case "task.confirm":
            guard case .confirm(let key) = end, source.canEnd(key) else {
                end = .idle
                break
            }
            _ = source.quit(key)
            end = end.step(.confirm, nowMs: nowMs)
        case "task.force":
            guard case .offerForce(let key) = end, source.canEnd(key) else {
                end = .idle
                break
            }
            source.force(key)
            end = end.step(.force, nowMs: nowMs)
        default: return
        }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        guard id == "task.find" else { return }
        find = text
        scroll.jump(to: 0)
        host.redraw()
    }

    override var holdsOpen: Bool { end != .idle && end != .done }

    override func debugState() -> [String: Any] {
        let stateName: String
        switch end {
        case .idle: stateName = "idle"
        case .confirm: stateName = "confirm"
        case .closing: stateName = "closing"
        case .offerForce: stateName = "offerForce"
        case .done: stateName = "done"
        }
        return ["measured": measured, "rows": rows.count, "shown": shown.count, "apps": rows.filter { $0.isApp }.count, "sort": host.config.taskmgr.sort.rawValue,
                "end": stateName, "endable": endable.count, "measuring": timer != nil, "cpu": Int(cpuNow.rounded()), "first": shown.first?.name ?? ""]
    }
}
