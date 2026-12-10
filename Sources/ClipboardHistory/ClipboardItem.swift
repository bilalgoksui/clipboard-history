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
    var isPinned: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, createdAt, kind, text, imageFileName, thumbFileName, isPinned
    }

    init(
        id: UUID,
        createdAt: Date,
        kind: Kind,
        text: String?,
        imageFileName: String?,
        thumbFileName: String?,
        isPinned: Bool = false
    ) {
        self.id = id
        self.createdAt = createdAt
        self.kind = kind
        self.text = text
        self.imageFileName = imageFileName
        self.thumbFileName = thumbFileName
        self.isPinned = isPinned
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        kind = try container.decode(Kind.self, forKey: .kind)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        imageFileName = try container.decodeIfPresent(String.self, forKey: .imageFileName)
        thumbFileName = try container.decodeIfPresent(String.self, forKey: .thumbFileName)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
    }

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
