// Which class draws which tab. A new tab is one line here.

import ConduCore

public enum PanelRegistry {
    public static func registerAll() {
        guard PanelFactory.makers.isEmpty else { return }
        let m: [PanelID: (PanelHost) -> Panel] = [
            .music: { MusicPanel(host: $0) },
            .notes: { NotesPanel(host: $0) },
            .todo: { TodoPanel(host: $0) },
            .calendar: { CalendarPanel(host: $0) },
            .ai: { AIPanel(host: $0) },
            .search: { SearchPanel(host: $0) },
            .tools: { ToolsPanel(host: $0) },
            .shelf: { ShelfPanel(host: $0) },
            .clipboard: { ClipboardPanel(host: $0) },
            .wallpapers: { WallpapersPanel(host: $0) },
            .screentime: { ScreenTimePanel(host: $0) },
            .taskmgr: { TaskPanel(host: $0) },
            .notifications: { NotificationsPanel(host: $0) },
            .controls: { ControlsPanel(host: $0) },
            .widgets: {
                let p = WidgetsPanel(host: $0)
                p.weather = WeatherTile(host: $0)
                return p
            },
        ]
        PanelFactory.makers = m
    }
}
