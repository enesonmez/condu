// Which class draws which tab. A new tab is one line here.

import ConduCore

public enum PanelRegistry {
    public static func registerAll() {
        guard PanelFactory.makers.isEmpty else { return }
        let m: [PanelID: (PanelHost) -> Panel] = [
            .notes: { NotesPanel(host: $0) },
            .todo: { TodoPanel(host: $0) },
            .calendar: { CalendarPanel(host: $0) },
        ]
        PanelFactory.makers = m
    }
}
