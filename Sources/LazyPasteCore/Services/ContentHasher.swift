import Foundation
import CryptoKit

public enum ContentHasher {
    public static func hash(draft: ClipboardDraft) -> String {
        var hasher = SHA256()
        hasher.update(data: Data(draft.kind.rawValue.utf8))
        hasher.update(data: Data([0x1F]))

        if let text = draft.plainText {
            hasher.update(data: Data(text.utf8))
        }
        hasher.update(data: Data([0x1F]))

        if let imageData = draft.imageData {
            hasher.update(data: imageData)
        }
        hasher.update(data: Data([0x1F]))

        if let richType = draft.richDataType {
            hasher.update(data: Data(richType.utf8))
        }
        if let richData = draft.richData {
            hasher.update(data: richData)
        }

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
