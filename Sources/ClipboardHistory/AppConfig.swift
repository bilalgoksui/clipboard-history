import Foundation

enum AppConfig {
    /// History size; MacHub can change it (`maxItems`), default 400.
    static var maxItems: Int {
        let value = UserDefaults.standard.integer(forKey: "maxItems")
        return value > 0 ? min(max(value, 10), 5000) : 400
    }
    static let maxPinnedItems = 8
    static let pollInterval: TimeInterval = 0.5
    static let pollTolerance: TimeInterval = 0.25
    static let maxTextBytes = 1_048_576
    static let maxImageBytes = 12 * 1024 * 1024
    static let thumbnailMaxPixel: CGFloat = 72
    static let logThumbnailMaxPixel: CGFloat = 320
    static let pasteDelay: TimeInterval = 0.08
    static let bundleIdentifier = "app.clipboardhistory"
    static let appName = "Clipboard History"
}
