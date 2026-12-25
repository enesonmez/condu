// The Task Manager tab: four small graphs (processors, memory, disks,
// network) and the apps that use the most, by memory or processor, with a
// box to find one. An app of your own can be ended from here: it is asked to
// quit first, as its own Quit would, and forced only if you say so again.
// The Mac is measured once a second while the tab is open, never otherwise.

import AppKit
import ConduCore

final class TaskPanel: Panel {
    private var rows: [TaskRow] = []
    private var before: [ProcID: UInt64] = [:]
    private var last: SystemSample?
    private var cpu = History(), memory = History(), disk = History(), net = History()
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

    private static let memoryColour = RGBA(0xB3, 0x8C, 0xFF)
    private static let diskColour = RGBA(0xFF, 0xB8, 0x4D)
    private static let netColour = RGBA(0x4D, 0xA6, 0xFF)
    /// Rates below this scale as if they were this (keeps idle graphs flat).
    private static let rateFloor = 256.0 * 1024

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
        // The graphs start anew next time; nothing of the Mac is held meanwhile.
        rows = []
        sorted = nil
        before = [:]
        last = nil
        icons = [:]
        measured = false
        cpu = History()
        memory = History()
        disk = History()
        net = History()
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
        let source = self.source, work = host.services.work, last = self.last
        work.run { [weak self] in
            let sample = source.sample(after: last)
            work.main {
                guard let self = self, self.looks == look else { return }
                self.measuring = false
                self.take(sample)
            }
        }
    }

    private func take(_ s: SystemSample) {
        defer { last = s }
        if let l = last, s.atNs > l.atNs {
            let elapsed = s.atNs - l.atNs
            let all = TaskLogic.delta(l.cpuAll, s.cpuAll)
            cpuNow = all > 0 ? min(100, Double(TaskLogic.delta(l.cpuBusy, s.cpuBusy)) * 100 / Double(all)) : 0
            memoryShare = s.memoryAll > 0 ? Double(s.memoryUsed) * 100 / Double(s.memoryAll) : 0
            diskRate = UInt64(Double(TaskLogic.delta(l.diskBytes, s.diskBytes)) * 1e9 / Double(elapsed))
            netRate = UInt64(Double(TaskLogic.delta(l.netBytes, s.netBytes)) * 1e9 / Double(elapsed))
            cpu.push(cpuNow)
            memory.push(memoryShare)
            disk.push(Double(diskRate))
            net.push(Double(netRate))
            rows = TaskLogic.group(before: before, now: s.procs, elapsedNs: elapsed, cpus: s.cpus, names: s.names)
            measured = true
        }
        before = Dictionary(s.procs.map { ($0.id, $0.cpuNs) }, uniquingKeysWith: { a, _ in a })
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
        let (tiles, afterTiles) = r.cutTop(54)
        let cells = tiles.columns(4, gap: 6)
        drawTile(p, cells[0], tr("CPU"), measured ? "\(Int(cpuNow.rounded()))%" : "–", cpu.points(floor: 100), p.accent)
        drawTile(p, cells[1], tr("RAM"), measured ? "\(Int(memoryShare.rounded()))%" : "–", memory.points(floor: 100), TaskPanel.memoryColour)
        drawTile(p, cells[2], tr("DISK"), measured ? TaskLogic.rateText(diskRate) : "–", disk.points(floor: TaskPanel.rateFloor), TaskPanel.diskColour)
        drawTile(p, cells[3], tr("NET"), measured ? TaskLogic.rateText(netRate) : "–", net.points(floor: TaskPanel.rateFloor), TaskPanel.netColour)
        let (head, list) = afterTiles.cutTop(6).1.cutTop(22)
        drawHead(p, head)
        drawList(p, list.cutTop(4).1)
    }

    private func drawTile(_ p: Painter, _ r: Rect, _ label: String, _ value: String, _ points: [Double], _ colour: RGBA) {
        p.card(r, radius: 10)
        let inner = r.inset(dx: 8, dy: 5)
        let (top, graph) = inner.cutTop(15)
        let vw = min(top.w * 0.7, p.measure(value, size: 11.5, weight: .semibold, digits: true).w + 2)
        p.text(label, in: top.cutRight(vw + 4).1, size: 9.5, weight: .semibold, color: p.subtext)
        p.text(value, in: top.cutRight(vw).0, size: 11.5, weight: .semibold, align: .right, digits: true)
        guard points.count > 1 else { return }
        let g = graph.cutTop(4).1
        let step = g.w / Double(points.count - 1)
        let line = points.enumerated().map { (x: g.x + Double($0.offset) * step, y: g.maxY - 1 - clamp($0.element, 0, 1) * (g.h - 2)) }
        p.clip(g) { p.polyline(line, colour, width: 1.4, fillBelow: g.maxY) }
    }

    private func drawHead(_ p: Painter, _ r: Rect) {
        let (box, rest) = r.cutLeft(min(170, r.w * 0.42))
        p.fill(box, p.veil(0.08), radius: box.h / 2)
        p.symbol("magnifyingglass", in: Rect(x: box.x + 5, y: box.y, w: 16, h: box.h), size: 10, color: p.subtext)
        p.field("task.find", in: Rect(x: box.x + 22, y: box.y + 3, w: box.w - 28, h: box.h - 6), text: find, placeholder: tr("Find an app"), size: 11)
        // The columns' names sort by them.
        var x = rest.maxX
        for (label, by, w) in [(tr("CPU"), SortBy.cpu, 44.0), (tr("Memory"), SortBy.memory, 64.0)] {
            let on = host.config.taskmgr.sort == by
            let cell = Rect(x: x - w, y: r.y, w: w, h: r.h)
            p.hit(cell, Action("task.sort", by.rawValue), radius: 6)
            p.text(label, in: cell.inset(dx: 4, dy: 0), size: 10.5, weight: on ? .semibold : .regular, color: on ? p.accent : p.subtext, align: .right)
            x -= w
        }
    }

    private func drawList(_ p: Painter, _ r: Rect) {
        guard measured else {
            p.text(tr("Measuring…"), in: r.centred(w: r.w, h: 20), size: 12, color: p.subtext, align: .centre)
            return
        }
        let list = shown
        guard !list.isEmpty else {
            p.text(tr("No app matches"), in: r.centred(w: r.w, h: 20), size: 12, color: p.subtext, align: .centre)
            return
        }
        let rowH = 22.0
        p.scroll(in: r, contentHeight: Double(list.count) * rowH, &scroll) { offset in
            for (i, row) in list.enumerated() {
                let line = Rect(x: r.x, y: r.y + Double(i) * rowH - offset, w: r.w - 6, h: rowH)
                guard line.maxY > r.y, line.y < r.maxY else { continue }
                drawRow(p, line, row)
            }
        }
    }

    private func drawRow(_ p: Painter, _ r: Rect, _ row: TaskRow) {
        let spot = Rect(x: r.x + 2, y: r.midY - 8, w: 16, h: 16)
        if let image = icon(row) { p.image(image, in: spot, fit: true) } else {
            p.symbol(row.isApp ? ["app.fill", "app"] : ["gearshape", "gear"], in: spot, size: 11, color: p.subtext)
        }
        let words = Rect(x: r.x + 26, y: r.y, w: r.w - 26, h: r.h)
        if end.target == row.key {
            drawEnding(p, words, row)
            return
        }
        let (cpuR, rest) = words.cutRight(44)
        let (memR, rest2) = rest.cutRight(64)
        let hot = row.cpu >= 50
        p.text(row.cpu < 0.05 ? "0%" : String(format: row.cpu < 10 ? "%.1f%%" : "%.0f%%", row.cpu), in: cpuR.inset(dx: 4, dy: 0), size: 11,
               color: hot ? TaskPanel.diskColour : p.subtext, align: .right, digits: true)
        p.text(TaskLogic.memoryText(row.memory), in: memR.inset(dx: 4, dy: 0), size: 11, color: p.subtext, align: .right, digits: true)
        var name = rest2
        if endable.contains(row.key) {
            let (x, left) = rest2.cutRight(22)
            p.iconButton("xmark", in: x.centred(w: 18, h: 18), Action("task.end", row.key), size: 7.5, color: p.subtext.alpha(0.8))
            name = left
        }
        p.text(row.name, in: name.cutRight(6).1, size: 12)
    }

    /// The row of the app being ended: what is asked, and the buttons.
    private func drawEnding(_ p: Painter, _ r: Rect, _ row: TaskRow) {
        func pill(_ label: String, _ action: String?, _ x: inout Double, danger: Bool) {
            let w = p.measure(label, size: 11, weight: .semibold).w + 18
            let b = Rect(x: x - w, y: r.y + 2, w: w, h: r.h - 4)
            if let action = action {
                p.fill(b, danger ? Painter.red : p.veil(0.10), radius: b.h / 2)
                p.hit(b, Action(action), radius: b.h / 2)
                p.text(label, in: b, size: 11, weight: .semibold, color: danger ? .white : p.text, align: .centre)
            } else {
                p.text(label, in: b, size: 11, weight: .semibold, color: p.subtext, align: .centre)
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
        p.text(row.name, in: Rect(x: r.x, y: r.y, w: max(0, x - r.x - 4), h: r.h), size: 12, weight: .medium)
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
