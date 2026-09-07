import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    let store = ClipboardStore()
    @Published var launchAtLoginEnabled = false

    private var monitor: ClipboardMonitor!
    private var hotKey = HotKeyManager()
    private var panel: HistoryPanelController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        launchAtLoginEnabled = LaunchAtLogin.isEnabled

        store.load()
        monitor = ClipboardMonitor(store: store)
        panel = HistoryPanelController(store: store, monitor: monitor)
        monitor.start()

        hotKey.onPressed = { [weak self] in
            self?.toggleHistory()
        }
        hotKey.register()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        hotKey.unregister()
    }

    func toggleHistory() {
        panel.toggle()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginEnabled = LaunchAtLogin.setEnabled(enabled)
    }

    func clearHistory() {
        store.clear()
    }
}
