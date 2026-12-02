import Foundation

public enum ClipboardKind: String, Codable, CaseIterable, Sendable {
    case text
    case image
    case rich

    public var title: String {
        switch self {
        case .text: return "文本"
        case .image: return "图片"
        case .rich: return "图文"
        }
    }

    public var symbolName: String {
        switch self {
        case .text: return "doc.text"
        case .image: return "photo"
        case .rich: return "doc.richtext"
        }
    }
}

public enum ClipboardFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case text
    case image
    case rich

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "全部"
        case .text: return "文本"
        case .image: return "图片"
        case .rich: return "图文"
        }
    }

    public var kind: ClipboardKind? {
        switch self {
        case .all: return nil
        case .text: return .text
        case .image: return .image
        case .rich: return .rich
        }
    }
}

public struct ClipboardItem: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let contentHash: String
    public let kind: ClipboardKind
    public let plainText: String?
    public let richDataPath: String?
    public let richDataType: String?
    public let imagePath: String?
    public let thumbPath: String?
    public let imageWidth: Int?
    public let imageHeight: Int?
    public let sourceAppName: String?
    public let sourceBundleID: String?
    public let charCount: Int
    public let byteSize: Int
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: UUID = UUID(),
        contentHash: String,
        kind: ClipboardKind,
        plainText: String? = nil,
        richDataPath: String? = nil,
        richDataType: String? = nil,
        imagePath: String? = nil,
        thumbPath: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        charCount: Int = 0,
        byteSize: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.contentHash = contentHash
        self.kind = kind
        self.plainText = plainText
        self.richDataPath = richDataPath
        self.richDataType = richDataType
        self.imagePath = imagePath
        self.thumbPath = thumbPath
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
        self.charCount = charCount
        self.byteSize = byteSize
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var previewText: String {
        guard let raw = plainText, !raw.isEmpty else { return "" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 360 {
            return trimmed
        }
        return String(trimmed.prefix(360)) + "…"
    }

    public var hasImage: Bool {
        thumbPath != nil || imagePath != nil
    }

    public var dimensionsLabel: String? {
        guard let w = imageWidth, let h = imageHeight, w > 0, h > 0 else { return nil }
        return "\(w) × \(h)"
    }

    public var metadataSummary: String {
        switch kind {
        case .text:
            return "\(charCount) 字符"
        case .image:
            if let dim = dimensionsLabel {
                return "\(dim) · \(Self.formatBytes(byteSize))"
            }
            return Self.formatBytes(byteSize)
        case .rich:
            if let dim = dimensionsLabel, charCount > 0 {
                return "\(charCount) 字 · \(dim)"
            }
            if charCount > 0 {
                return "\(charCount) 字符 · 富文本"
            }
            return "图文内容"
        }
    }

    public func relativeTimeString(relativeTo now: Date = Date()) -> String {
        let interval = max(0, now.timeIntervalSince(updatedAt))
        if interval < 45 {
            return "刚刚"
        }
        let minutes = Int(interval / 60)
        if minutes < 60 {
            return "\(minutes) 分钟前"
        }
        let hours = Int(interval / 3600)
        if hours < 24 {
            return "\(hours) 小时前"
        }
        let days = Int(interval / 86400)
        if days == 1 {
            return "昨天"
        }
        if days < 7 {
            return "\(days) 天前"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: updatedAt)
    }

    private static func formatBytes(_ bytes: Int) -> String {
        if bytes < 1024 {
            return "\(bytes) B"
        }
        let kb = Double(bytes) / 1024.0
        if kb < 1024 {
            return String(format: "%.0f KB", kb)
        }
        let mb = kb / 1024.0
        return String(format: "%.1f MB", mb)
    }
}

public struct ClipboardDraft: Sendable {
    public let kind: ClipboardKind
    public let plainText: String?
    public let imageData: Data?
    public let richData: Data?
    public let richDataType: String?
    public let sourceAppName: String?
    public let sourceBundleID: String?
    public let timestamp: Date

    public init(
        kind: ClipboardKind,
        plainText: String? = nil,
        imageData: Data? = nil,
        richData: Data? = nil,
        richDataType: String? = nil,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        timestamp: Date = Date()
    ) {
        self.kind = kind
        self.plainText = plainText
        self.imageData = imageData
        self.richData = richData
        self.richDataType = richDataType
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
        self.timestamp = timestamp
    }
}
