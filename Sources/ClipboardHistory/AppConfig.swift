import Foundation

enum AppConfig {
    static let maxItems = 400
    static let maxPinnedItems = 8
    static let pollInterval: TimeInterval = 0.5
    static let pollTolerance: TimeInterval = 0.25
    static let maxTextBytes = 1_048_576
    static let maxImageBytes = 12 * 1024 * 1024
    static let thumbnailMaxPixel: CGFloat = 72
    static let pasteDelay: TimeInterval = 0.08
    static let bundleIdentifier = "app.clipboardhistory"
    static let appName = "Clipboard History"
}
