import SwiftUI

@main
struct ClipboardHistoryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("logEnabled") private var logEnabled = true
    /// MacHub can hide the icon; the panel still opens with ⇧⌘V.
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true

    var body: some Scene {
        MenuBarExtra(AppConfig.appName, systemImage: "doc.on.clipboard", isInserted: $showMenuBarIcon) {
            Button("Geçmişi Göster  ⇧⌘V") {
                appDelegate.toggleHistory()
            }
            Button("Kopya Günlüğü…") {
                appDelegate.showLog()
            }
            Divider()
            Toggle("Kopya günlüğü tut", isOn: $logEnabled)
            Toggle(
                "Girişte otomatik başlat",
                isOn: Binding(
                    get: { appDelegate.launchAtLoginEnabled },
                    set: { appDelegate.setLaunchAtLogin($0) }
                )
            )
            Toggle(
                "Ekran görüntülerini panoya kopyala",
                isOn: Binding(
                    get: { appDelegate.copyScreenshotsEnabled },
                    set: { appDelegate.setCopyScreenshots($0) }
                )
            )
            Button("Geçmişi Temizle") {
                appDelegate.clearHistory()
            }
            Divider()
            Button("Çıkış") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
