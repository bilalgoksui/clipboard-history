import Foundation

struct ClipboardItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable {
        case text
        case image
    }

    let id: UUID
    let createdAt: Date
    let kind: Kind
    var text: String?
    var imageFileName: String?
    var thumbFileName: String?

    var preview: String {
        switch kind {
        case .text:
            let value = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if value.count <= 160 { return value }
            return String(value.prefix(160)) + "…"
        case .image:
            return "Görüntü"
        }
    }
}
