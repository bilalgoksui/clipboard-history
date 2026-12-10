import SwiftUI

@main
struct ClipboardHistoryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra(AppConfig.appName, systemImage: "doc.on.clipboard") {
            Button("Geçmişi Göster  ⇧⌘V") {
                appDelegate.toggleHistory()
            }
            Divider()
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
