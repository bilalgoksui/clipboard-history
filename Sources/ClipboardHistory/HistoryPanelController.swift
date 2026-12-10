import AppKit
import SwiftUI

@MainActor
final class HistorySelection: ObservableObject {
    @Published var selectedID: ClipboardItem.ID?
}

@MainActor
final class HistoryPanelController {
    private let store: ClipboardStore
    private let monitor: ClipboardMonitor
    private let selection = HistorySelection()
    var onShowLog: (() -> Void)?

    private var panel: NSPanel?
    private var localMonitor: Any?
    private var mouseMonitor: Any?

    init(store: ClipboardStore, monitor: ClipboardMonitor) {
        self.store = store
        self.monitor = monitor
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        if panel == nil {
            panel = makePanel()
        }
        selection.selectedID = store.items.first?.id
        positionNearMouse()
        panel?.makeKeyAndOrderFront(nil)
        installMonitors()
    }

    func hide() {
        removeMonitors()
        panel?.orderOut(nil)
    }

    private func pasteSelected() {
        guard
            let id = selection.selectedID,
            let item = store.items.first(where: { $0.id == id })
        else { return }
        paste(item)
    }

    private func togglePinSelected() {
        guard
            let id = selection.selectedID,
            let item = store.items.first(where: { $0.id == id })
        else { return }
        store.togglePin(item)
    }

    func paste(_ item: ClipboardItem) {
        store.bumpToTop(item)
        PasteService.write(item, store: store)
        monitor.noteInternalWrite()
        hide()
        DispatchQueue.main.asyncAfter(deadline: .now() + AppConfig.pasteDelay) {
            if PasteService.requestAccessibility() {
                PasteService.simulatePaste()
            }
        }
    }

    private func moveSelection(_ delta: Int) {
        let items = store.items
        guard !items.isEmpty else { return }
        let current = items.firstIndex(where: { $0.id == selection.selectedID }) ?? 0
        let next = min(max(current + delta, 0), items.count - 1)
        selection.selectedID = items[next].id
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 440),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = AppConfig.appName
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true

        let root = HistoryView(
            store: store,
            selection: selection,
            onSelect: { [weak self] item in
                self?.paste(item)
            },
            onShowLog: { [weak self] in
                self?.onShowLog?()
            }
        )
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(x: 0, y: 0, width: 360, height: 440)
        panel.contentView = hosting
        return panel
    }

    private func positionNearMouse() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let size = panel.frame.size
        var origin = NSPoint(x: mouse.x - size.width / 2, y: mouse.y - size.height - 16)
        origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
        origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        panel.setFrameOrigin(origin)
    }

    private func installMonitors() {
        removeMonitors()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let code = event.keyCode
            let handled = MainActor.assumeIsolated {
                self.handleKeyCode(code)
            }
            return handled ? nil : event
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            Task { @MainActor in
                self?.hide()
            }
        }
    }

    private func handleKeyCode(_ keyCode: UInt16) -> Bool {
        guard panel?.isKeyWindow == true else { return false }
        switch keyCode {
        case 53:
            hide()
            return true
        case 36, 76:
            pasteSelected()
            return true
        case 125:
            moveSelection(1)
            return true
        case 126:
            moveSelection(-1)
            return true
        case 35: // P
            togglePinSelected()
            return true
        default:
            return false
        }
    }

    private func removeMonitors() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
    }
}
