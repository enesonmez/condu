// Which class draws which tab. A new tab is one line here.

import ConduCore

public enum PanelRegistry {
    public static func registerAll() {
        guard PanelFactory.makers.isEmpty else { return }
        // Tabs are added here as they are built.
    }
}
