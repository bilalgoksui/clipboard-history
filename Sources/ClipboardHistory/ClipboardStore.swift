import AppKit
import CryptoKit
import Foundation

@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    private let fileManager = FileManager.default
    private var thumbnailCache: [UUID: NSImage] = [:]
    private(set) lazy var log = CopyLog(root: rootURL)

    private var rootURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent("ClipboardHistory", isDirectory: true)
    }

    private var catalogURL: URL {
        rootURL.appendingPathComponent("items.json")
    }

    private var imagesURL: URL {
        rootURL.appendingPathComponent("images", isDirectory: true)
    }

    private var thumbsURL: URL {
        rootURL.appendingPathComponent("thumbs", isDirectory: true)
    }

    func load() {
        ensureDirectories()
        guard let data = try? Data(contentsOf: catalogURL) else {
            items = []
            return
        }
        let decoded = (try? JSONDecoder().decode([ClipboardItem].self, from: data)) ?? []
        items = decoded
        sortPinnedToTop()
        enforcePinCap()
        _ = takeUnpinnedOverflow()
        pruneOrphans()
    }

    func clear() {
        let removed = items.filter { !$0.isPinned }
        items = items.filter(\.isPinned)
        persist()
        for item in removed {
            thumbnailCache.removeValue(forKey: item.id)
            removeFiles(for: item)
        }
    }

    func remove(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items.remove(at: index)
        persist()
        thumbnailCache.removeValue(forKey: item.id)
        removeFiles(for: item)
    }

    func togglePin(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        var updated = items[index]
        if updated.isPinned {
            updated.isPinned = false
            items.remove(at: index)
            items.insert(updated, at: items.prefix(while: \.isPinned).count)
        } else {
            let pinnedCount = items.filter(\.isPinned).count
            guard pinnedCount < AppConfig.maxPinnedItems else { return }
            updated.isPinned = true
            items.remove(at: index)
            items.insert(updated, at: 0)
        }
        persist()
    }

    func bumpToTop(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let current = items[index]
        items.remove(at: index)
        let insertAt = current.isPinned ? 0 : items.prefix(while: \.isPinned).count
        guard index != insertAt else {
            items.insert(current, at: insertAt)
            return
        }
        items.insert(current, at: insertAt)
        persist()
    }

    func thumbnail(for item: ClipboardItem) -> NSImage? {
        guard item.kind == .image else { return nil }
        if let cached = thumbnailCache[item.id] {
            return cached
        }
        guard let name = item.thumbFileName else { return nil }
        let url = thumbsURL.appendingPathComponent(name)
        guard let image = NSImage(contentsOf: url) else { return nil }
        thumbnailCache[item.id] = image
        return image
    }

    func imageData(for item: ClipboardItem) -> Data? {
        guard let name = item.imageFileName else { return nil }
        return try? Data(contentsOf: imagesURL.appendingPathComponent(name))
    }

    func ingestText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard trimmed.utf8.count <= AppConfig.maxTextBytes else { return }
        let latest = items.first(where: { !$0.isPinned }) ?? items.first
        if latest?.kind == .text, latest?.text == trimmed {
            return
        }
        log.append(text: trimmed)
        prepend(
            ClipboardItem(
                id: UUID(),
                createdAt: Date(),
                kind: .text,
                text: trimmed,
                imageFileName: nil,
                thumbFileName: nil
            )
        )
    }

    func ingestImageData(_ data: Data) {
        guard !data.isEmpty, data.count <= AppConfig.maxImageBytes else { return }
        let latest = items.first(where: { !$0.isPinned }) ?? items.first
        if let last = latest, last.kind == .image, let lastData = imageData(for: last) {
            if SHA256.hash(data: lastData) == SHA256.hash(data: data) {
                return
            }
        }
        guard let png = pngData(fromClipboardData: data) else { return }
        if CopyLog.isEnabled, let logThumb = jpegThumbnail(from: png, maxPixel: AppConfig.logThumbnailMaxPixel) {
            log.append(imageThumbnail: logThumb)
        }
        ensureDirectories()
        let id = UUID()
        let imageName = "\(id.uuidString).png"
        let thumbName = "\(id.uuidString).jpg"
        let imageURL = imagesURL.appendingPathComponent(imageName)
        do {
            try png.write(to: imageURL, options: .atomic)
            if let thumb = jpegThumbnail(from: png) {
                try thumb.write(to: thumbsURL.appendingPathComponent(thumbName), options: .atomic)
            }
        } catch {
            try? fileManager.removeItem(at: imageURL)
            return
        }
        prepend(
            ClipboardItem(
                id: id,
                createdAt: Date(),
                kind: .image,
                text: nil,
                imageFileName: imageName,
                thumbFileName: thumbName
            )
        )
    }

    /// Drops the oldest unpinned items beyond the current history size.
    func applyLimit() {
        let overflow = takeUnpinnedOverflow()
        guard !overflow.isEmpty else { return }
        persist()
        for old in overflow {
            thumbnailCache.removeValue(forKey: old.id)
            removeFiles(for: old)
        }
    }

    private func prepend(_ item: ClipboardItem) {
        items.insert(item, at: items.prefix(while: \.isPinned).count)
        let overflow = takeUnpinnedOverflow()
        persist()
        for old in overflow {
            thumbnailCache.removeValue(forKey: old.id)
            removeFiles(for: old)
        }
    }

    private func sortPinnedToTop() {
        items = items.filter(\.isPinned) + items.filter { !$0.isPinned }
    }

    private func enforcePinCap() {
        var pinnedSeen = 0
        for index in items.indices where items[index].isPinned {
            if pinnedSeen >= AppConfig.maxPinnedItems {
                items[index].isPinned = false
            } else {
                pinnedSeen += 1
            }
        }
        sortPinnedToTop()
    }

    private func takeUnpinnedOverflow() -> [ClipboardItem] {
        let pinned = items.filter(\.isPinned)
        var unpinned = items.filter { !$0.isPinned }
        guard unpinned.count > AppConfig.maxItems else {
            items = pinned + unpinned
            return []
        }
        let overflow = Array(unpinned.suffix(unpinned.count - AppConfig.maxItems))
        unpinned = Array(unpinned.prefix(AppConfig.maxItems))
        items = pinned + unpinned
        return overflow
    }

    private func persist() {
        ensureDirectories()
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: catalogURL, options: .atomic)
        } catch {
            // Local-only store; skip noisy error UI.
        }
    }

    private func ensureDirectories() {
        for url in [rootURL, imagesURL, thumbsURL] {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    private func removeFiles(for item: ClipboardItem) {
        if let name = item.imageFileName {
            try? fileManager.removeItem(at: imagesURL.appendingPathComponent(name))
        }
        if let name = item.thumbFileName {
            try? fileManager.removeItem(at: thumbsURL.appendingPathComponent(name))
        }
    }

    private func pruneOrphans() {
        let imageNames = Set(items.compactMap(\.imageFileName))
        let thumbNames = Set(items.compactMap(\.thumbFileName))
        removeUnknownFiles(in: imagesURL, keeping: imageNames)
        removeUnknownFiles(in: thumbsURL, keeping: thumbNames)
    }

    private func removeUnknownFiles(in directory: URL, keeping names: Set<String>) {
        guard let files = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return
        }
        for url in files where !names.contains(url.lastPathComponent) {
            try? fileManager.removeItem(at: url)
        }
    }

    private func pngData(fromClipboardData data: Data) -> Data? {
        if let image = NSImage(data: data) {
            return pngRepresentation(of: image) ?? data
        }
        return data
    }

    private func pngRepresentation(of image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .png, properties: [:])
    }

    private func jpegThumbnail(from png: Data, maxPixel: CGFloat = AppConfig.thumbnailMaxPixel) -> Data? {
        guard let image = NSImage(data: png) else { return nil }
        let size = image.size
        let longest = max(size.width, size.height, 1)
        let scale = min(maxPixel / longest, 1)
        let target = NSSize(width: max(size.width * scale, 1), height: max(size.height * scale, 1))
        let thumb = NSImage(size: target)
        thumb.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .medium
        image.draw(
            in: NSRect(origin: .zero, size: target),
            from: NSRect(origin: .zero, size: size),
            operation: .copy,
            fraction: 1
        )
        thumb.unlockFocus()
        guard let tiff = thumb.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.7])
    }
}
