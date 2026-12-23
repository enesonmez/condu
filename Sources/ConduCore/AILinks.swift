// The well-known assistants, and the user's own (apps on this Mac or websites,
// from `[[ai.apps]]` in config.toml): what the AI tab shows and Settings switches (pure).

import Foundation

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
