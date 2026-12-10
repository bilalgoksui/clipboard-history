import AppKit
import Foundation

/// Watches the macOS screenshot folder and copies each new screenshot to the
/// general pasteboard. ClipboardMonitor then records it like any other copy.
@MainActor
final class ScreenshotWatcher {
    private var source: DispatchSourceFileSystemObject?
    private var folder: URL?
    private var knownNames: Set<String> = []

    func start() {
        stop()
        let folder = Self.screenshotFolder()
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        self.folder = folder
        knownNames = Set(Self.contents(of: folder))

        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.scan() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
    }

    func stop() {
        source?.cancel()
        source = nil
    }

    private func scan() {
        guard let folder else { return }
        let names = Self.contents(of: folder)
        let added = names.filter { !knownNames.contains($0) }
        knownNames = Set(names)
        for name in added where !name.hasPrefix(".") {
            let url = folder.appendingPathComponent(name)
            if Self.isScreenCapture(url) {
                copy(url, attemptsLeft: 10)
            }
        }
    }

    /// The file can appear before it is fully written, so retry briefly.
    private func copy(_ url: URL, attemptsLeft: Int) {
        if let data = Self.pngData(at: url) {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setData(data, forType: .png)
            return
        }
        guard attemptsLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.copy(url, attemptsLeft: attemptsLeft - 1)
        }
    }

    private static func pngData(at url: URL) -> Data? {
        guard let data = try? Data(contentsOf: url), let rep = NSBitmapImageRep(data: data) else { return nil }
        if url.pathExtension.lowercased() == "png" { return data }
        return rep.representation(using: .png, properties: [:])
    }

    private static func isScreenCapture(_ url: URL) -> Bool {
        getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0
    }

    private static func contents(of folder: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    }

    private static func screenshotFolder() -> URL {
        if let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !location.isEmpty {
            return URL(fileURLWithPath: (location as NSString).expandingTildeInPath, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
    }
}
