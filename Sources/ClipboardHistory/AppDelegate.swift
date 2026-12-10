import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    let store = ClipboardStore()
    @Published var launchAtLoginEnabled = false
    @Published var copyScreenshotsEnabled = UserDefaults.standard.object(forKey: "copyScreenshots") as? Bool ?? true

    private var monitor: ClipboardMonitor!
    private var hotKey = HotKeyManager()
    private var panel: HistoryPanelController!
    private let screenshots = ScreenshotWatcher()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        launchAtLoginEnabled = LaunchAtLogin.isEnabled

        store.load()
        monitor = ClipboardMonitor(store: store)
        panel = HistoryPanelController(store: store, monitor: monitor)
        monitor.start()
        if copyScreenshotsEnabled {
            screenshots.start()
        }

        hotKey.onPressed = { [weak self] in
            self?.toggleHistory()
        }
        hotKey.register()

        HubLink.start { [weak self] in
            guard let self else { return }
            self.launchAtLoginEnabled = LaunchAtLogin.isEnabled
            let screenshots = UserDefaults.standard.object(forKey: "copyScreenshots") as? Bool ?? true
            if screenshots != self.copyScreenshotsEnabled {
                self.setCopyScreenshots(screenshots)
            }
            self.store.applyLimit()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        screenshots.stop()
        hotKey.unregister()
    }

    func toggleHistory() {
        panel.toggle()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginEnabled = LaunchAtLogin.setEnabled(enabled)
        HubLink.reportLaunchAtLogin()
    }

    func setCopyScreenshots(_ enabled: Bool) {
        copyScreenshotsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "copyScreenshots")
        if enabled {
            screenshots.start()
        } else {
            screenshots.stop()
        }
    }

    func clearHistory() {
        store.clear()
    }
}
