// The AI tab: the well-known assistants a click away, and the user's own
// (apps on this Mac or websites, from `[[ai.apps]]` in config.toml). A tile
// only opens the page or starts the app; Condu itself sends them nothing.

import AppKit
import ConduCore

public struct AITile: Equatable {
    public enum Face: Equatable {
        case brand(String)
        /// The app's own icon, read from its path.
        case app(String)
        /// A website the user added.
        case site
    }

    public var name: String
    public var target: String
    public var face: Face
}

public enum AILinks {
    /// id (as `ai.show` names it), name, brand picture, address.
    public static let all: [(id: String, name: String, brand: String, url: String)] = [
        ("chatgpt", "ChatGPT", "chatgpt", "https://chatgpt.com/"),
        ("claude", "Claude", "claude", "https://claude.ai/"),
        ("gemini", "Gemini", "gemini", "https://gemini.google.com/"),
        ("perplexity", "Perplexity", "perplexity", "https://www.perplexity.ai/"),
        ("copilot", "Copilot", "copilot", "https://copilot.microsoft.com/"),
        ("grok", "Grok", "grok", "https://grok.com/"),
        ("deepseek", "DeepSeek", "deepseek", "https://chat.deepseek.com/"),
        ("meta", "Meta AI", "metaai", "https://www.meta.ai/"),
        ("mistral", "Mistral", "mistral", "https://chat.mistral.ai/"),
        ("qwen", "Qwen", "qwen", "https://chat.qwen.ai/"),
        ("kimi", "Kimi", "kimi", "https://www.kimi.com/"),
        ("notebooklm", "NotebookLM", "notebooklm", "https://notebooklm.google.com/"),
        ("poe", "Poe", "poe", "https://poe.com/"),
        ("huggingchat", "HuggingChat", "huggingface", "https://huggingface.co/chat/"),
    ]

    /// The most tiles the tab has room for: three rows of seven.
    public static let most = 21
    static let longestName = 24

    public static func isSite(_ target: String) -> Bool {
        let low = target.lowercased()
        return low.hasPrefix("https://") || low.hasPrefix("http://")
    }

    /// Whether a tile for `target` could open anything: a web address, or an app there is.
    public static func opens(_ target: String, exists: (String) -> Bool) -> Bool {
        if isSite(target) { return URL(string: target)?.host?.isEmpty == false }
        return target.hasPrefix("/") && target.hasSuffix(".app") && exists(target)
    }

    /// The tiles the tab shows: the built-in ones that are wanted, then the user's own that can be opened.
    public static func tiles(_ cfg: AIConfig, exists: (String) -> Bool) -> [AITile] {
        let built = all.filter { cfg.show.isEmpty || cfg.show.contains($0.id) }
            .map { AITile(name: $0.name, target: $0.url, face: .brand($0.brand)) }
        let own = cfg.apps.filter { opens($0.target, exists: exists) }.map {
            AITile(name: String($0.name.prefix(longestName)).trimmingCharacters(in: .whitespaces), target: $0.target, face: isSite($0.target) ? .site : .app($0.target))
        }
        return Array((built + own).prefix(most))
    }
}

final class AIPanel: Panel {
    private var icons: [String: NSImage] = [:]

    init(host: PanelHost) {
        super.init(id: .ai, host: host)
    }

    private var tiles: [AITile] {
        AILinks.tiles(host.config.ai) { FileManager.default.fileExists(atPath: $0) }
    }

    override func closed() {
        icons.removeAll()
    }

    override func draw(_ p: Painter, _ r: Rect) {
        let tiles = self.tiles
        guard !tiles.isEmpty else {
            p.empty("sparkles", tr("No assistants shown"), tr("Choose which ones in Settings."), in: r)
            return
        }
        let columns = tiles.count <= 10 ? 5 : 7
        let rows = (tiles.count + columns - 1) / columns
        let cellH = min(r.h / Double(rows), 96)
        let top = r.y + (r.h - cellH * Double(rows)) / 2
        for (i, tile) in tiles.enumerated() {
            let cell = Rect(x: r.x + r.w / Double(columns) * Double(i % columns), y: top + cellH * Double(i / columns),
                            w: r.w / Double(columns), h: cellH).inset(dx: 3, dy: 3)
            p.hit(cell, Action("ai.open", String(i)), radius: 12)
            let nameH = 16.0
            let side = min(cell.h - nameH - 14, rows <= 2 ? 34 : 26)
            let icon = Rect(x: cell.midX - side / 2, y: cell.y + (cell.h - side - nameH - 4) / 2, w: side, h: side)
            switch tile.face {
            case .brand(let name):
                if !p.brand(name, in: icon) { p.symbol("sparkles", in: icon, size: side * 0.7, color: p.accent) }
            case .app(let path):
                if icons[path] == nil { icons[path] = NSWorkspace.shared.icon(forFile: path) }
                if let img = icons[path] { p.image(img, in: icon, fit: true) }
            case .site:
                p.symbol("globe", in: icon, size: side * 0.75, color: p.subtext)
            }
            p.text(tile.name, in: Rect(x: cell.x + 2, y: icon.maxY + 4, w: cell.w - 4, h: nameH), size: 10.5, weight: .medium,
                   color: p.subtext, align: .centre)
        }
    }

    override func act(_ action: Action) {
        guard action.id == "ai.open", let i = Int(action.arg), tiles.indices.contains(i) else { return }
        let tile = tiles[i]
        if AILinks.isSite(tile.target) {
            guard let url = URL(string: tile.target) else { return }
            host.open(url)
        } else {
            host.open(URL(fileURLWithPath: tile.target))
        }
        host.collapse()
    }

    override func debugState() -> [String: Any] {
        ["tiles": tiles.map(\.name)]
    }
}
