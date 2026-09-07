import AppKit
import Foundation

@MainActor
final class ClipboardMonitor {
    private let store: ClipboardStore
    private let pasteboard = NSPasteboard.general
    private var timer: Timer?
    private var lastChangeCount: Int = -1
    private var ignoreUntil: Date?

    init(store: ClipboardStore) {
        self.store = store
    }

    func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: AppConfig.pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
        timer.tolerance = AppConfig.pollTolerance
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func noteInternalWrite() {
        lastChangeCount = pasteboard.changeCount
        ignoreUntil = Date().addingTimeInterval(AppConfig.pollInterval + 0.2)
    }

    private func poll() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        if let ignoreUntil, ignoreUntil > Date() {
            return
        }
        ingest(pasteboard)
    }

    private func ingest(_ pasteboard: NSPasteboard) {
        let types = Set(pasteboard.types ?? [])
        if types.contains(Self.concealedType) || types.contains(Self.transientType) {
            return
        }

        let text = pasteboard.string(forType: .string)
        let imageData = Self.imageData(from: pasteboard)
        let meaningfulText = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if let imageData {
            let textLooksLikeURL = Self.looksLikeURL(meaningfulText)
            if meaningfulText.isEmpty || textLooksLikeURL {
                store.ingestImageData(imageData)
                return
            }
        }

        if !meaningfulText.isEmpty {
            store.ingestText(meaningfulText)
        } else if let imageData {
            store.ingestImageData(imageData)
        }
    }

    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    private static func imageData(from pasteboard: NSPasteboard) -> Data? {
        if let png = pasteboard.data(forType: .png), !png.isEmpty {
            return png
        }
        if let tiff = pasteboard.data(forType: .tiff), !tiff.isEmpty {
            return tiff
        }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType("public.jpeg")), !jpeg.isEmpty {
            return jpeg
        }
        return nil
    }

    private static func looksLikeURL(_ text: String) -> Bool {
        guard !text.isEmpty, !text.contains(where: \.isNewline) else { return false }
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https" || scheme == "file"
    }
}
