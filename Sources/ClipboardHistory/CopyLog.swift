import AppKit
import Foundation

struct LogEntry: Codable, Identifiable {
    let id = UUID()
    var t: Double
    var text: String?
    var thumb: String?

    enum CodingKeys: String, CodingKey { case t, text, thumb }

    var date: Date { Date(timeIntervalSince1970: t) }
}

/// Append-only log of every copy (text in full, images as a small JPEG),
/// capped by size; the oldest entries are trimmed first.
/// Settings (MacHub): `logEnabled` (Bool, default true), `logMaxMB` (Int 1–100, default 5).
@MainActor
final class CopyLog: ObservableObject {
    @Published private(set) var entries: [LogEntry] = []

    private let fileManager = FileManager.default
    private let fileURL: URL
    private let thumbsURL: URL
    private var size: Int?
    private var loaded = false

    init(root: URL) {
        fileURL = root.appendingPathComponent("copylog.jsonl")
        thumbsURL = root.appendingPathComponent("log-thumbs", isDirectory: true)
    }

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "logEnabled") as? Bool ?? true
    }

    private var capBytes: Int {
        let mb = UserDefaults.standard.integer(forKey: "logMaxMB")
        return (mb > 0 ? min(max(mb, 1), 100) : 5) * 1_048_576
    }

    func append(text: String) {
        guard Self.isEnabled else { return }
        write(LogEntry(t: Date().timeIntervalSince1970, text: text, thumb: nil), extraBytes: 0)
    }

    func append(imageThumbnail jpeg: Data) {
        guard Self.isEnabled else { return }
        try? fileManager.createDirectory(at: thumbsURL, withIntermediateDirectories: true)
        let name = "\(UUID().uuidString).jpg"
        guard (try? jpeg.write(to: thumbsURL.appendingPathComponent(name), options: .atomic)) != nil else { return }
        write(LogEntry(t: Date().timeIntervalSince1970, text: nil, thumb: name), extraBytes: jpeg.count)
    }

    /// Loads the whole log, newest first.
    func reload() {
        entries = readLines().compactMap(Self.decode).reversed()
        loaded = true
    }

    func image(for entry: LogEntry) -> NSImage? {
        guard let name = entry.thumb else { return nil }
        return NSImage(contentsOf: thumbsURL.appendingPathComponent(name))
    }

    func copyToPasteboard(_ entry: LogEntry) {
        let pasteboard = NSPasteboard.general
        if let text = entry.text {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        } else if let tiff = image(for: entry)?.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            pasteboard.clearContents()
            pasteboard.setData(png, forType: .png)
        }
    }

    /// Re-applies the size cap (e.g. after MacHub lowers `logMaxMB`).
    func applyCap() {
        if currentSize() > capBytes { trim() }
    }

    private func write(_ entry: LogEntry, extraBytes: Int) {
        guard var line = try? JSONEncoder().encode(entry) else { return }
        line.append(0x0A)
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(line)
            try? handle.close()
        } else {
            guard (try? line.write(to: fileURL, options: .atomic)) != nil else { return }
        }
        // When size is unknown it is read from disk, which already includes this entry.
        if let size { self.size = size + line.count + extraBytes }
        if loaded { entries.insert(entry, at: 0) }
        applyCap()
    }

    private func trim() {
        var lines = readLines()
        var total = currentSize()
        let target = capBytes * 9 / 10
        var dropped = 0
        while total > target, dropped < lines.count {
            let line = lines[dropped]
            total -= line.utf8.count + 1
            if let thumb = Self.decode(line)?.thumb {
                let url = thumbsURL.appendingPathComponent(thumb)
                total -= (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                try? fileManager.removeItem(at: url)
            }
            dropped += 1
        }
        lines.removeFirst(dropped)
        let kept = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        try? Data(kept.utf8).write(to: fileURL, options: .atomic)
        size = nil
        if loaded { reload() }
    }

    private func currentSize() -> Int {
        if let size { return size }
        let fileSize = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let thumbs = (try? fileManager.contentsOfDirectory(at: thumbsURL, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let total = thumbs.reduce(fileSize) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        size = total
        return total
    }

    private func readLines() -> [String] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }

    private static func decode(_ line: String) -> LogEntry? {
        try? JSONDecoder().decode(LogEntry.self, from: Data(line.utf8))
    }
}
