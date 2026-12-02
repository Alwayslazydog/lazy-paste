import Foundation
import Combine

public final class ClipboardStore: ObservableObject {
    public let storageDirectory: URL
    public let mediaStore: MediaStore
    public let maxCount: Int

    private let db: SQLiteDatabase
    private let changeSubject = PassthroughSubject<Void, Never>()

    public var changesPublisher: AnyPublisher<Void, Never> {
        changeSubject.eraseToAnyPublisher()
    }

    public init(
        storageDirectory: URL = AppConfig.defaultStorageDirectory,
        maxCount: Int = AppConfig.maxHistoryCount
    ) throws {
        self.storageDirectory = storageDirectory
        self.maxCount = max(1, maxCount)

        try FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        self.mediaStore = try MediaStore(baseDirectory: storageDirectory)

        let dbPath = storageDirectory.appendingPathComponent("history.sqlite").path
        self.db = try SQLiteDatabase(path: dbPath)
        try createSchema()
    }

    private func createSchema() throws {
        try db.sync {
            try db.execute("""
                CREATE TABLE IF NOT EXISTS clipboard_items (
                    id TEXT PRIMARY KEY,
                    content_hash TEXT NOT NULL UNIQUE,
                    kind TEXT NOT NULL,
                    plain_text TEXT,
                    rich_data_path TEXT,
                    rich_data_type TEXT,
                    image_path TEXT,
                    thumb_path TEXT,
                    image_width INTEGER,
                    image_height INTEGER,
                    source_app_name TEXT,
                    source_bundle_id TEXT,
                    char_count INTEGER NOT NULL DEFAULT 0,
                    byte_size INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_clipboard_updated_at ON clipboard_items(updated_at DESC);
                CREATE INDEX IF NOT EXISTS idx_clipboard_kind_updated ON clipboard_items(kind, updated_at DESC);
                CREATE INDEX IF NOT EXISTS idx_clipboard_hash ON clipboard_items(content_hash);
            """)
        }
    }

    @discardableResult
    public func save(draft: ClipboardDraft) throws -> ClipboardItem {
        let contentHash = ContentHasher.hash(draft: draft)
        let now = draft.timestamp.timeIntervalSince1970

        // Check existing first so we skip redundant image disk writes on duplicates.
        let existing: ClipboardItem? = try db.sync {
            let rows = try db.query(
                "SELECT \(Self.selectColumns) FROM clipboard_items WHERE content_hash = ? LIMIT 1;",
                bindings: [.text(contentHash)],
                map: Self.mapRow
            )
            guard let item = rows.first else { return nil }

            let updatedSourceName = draft.sourceAppName ?? item.sourceAppName
            let updatedSourceBundle = draft.sourceBundleID ?? item.sourceBundleID
            try db.run(
                """
                UPDATE clipboard_items
                SET updated_at = ?, source_app_name = ?, source_bundle_id = ?
                WHERE id = ?;
                """,
                bindings: [
                    .double(now),
                    updatedSourceName.map(SQLiteValue.text) ?? .null,
                    updatedSourceBundle.map(SQLiteValue.text) ?? .null,
                    .text(item.id.uuidString)
                ]
            )
            return ClipboardItem(
                id: item.id,
                contentHash: item.contentHash,
                kind: item.kind,
                plainText: item.plainText,
                richDataPath: item.richDataPath,
                richDataType: item.richDataType,
                imagePath: item.imagePath,
                thumbPath: item.thumbPath,
                imageWidth: item.imageWidth,
                imageHeight: item.imageHeight,
                sourceAppName: updatedSourceName,
                sourceBundleID: updatedSourceBundle,
                charCount: item.charCount,
                byteSize: item.byteSize,
                createdAt: item.createdAt,
                updatedAt: draft.timestamp
            )
        }

        if let existing {
            notifyChanged()
            return existing
        }

        var storedImage: StoredImageResult?
        if let imageData = draft.imageData {
            storedImage = try mediaStore.saveImage(data: imageData, hash: contentHash)
        }

        var richRelPath: String?
        if let richData = draft.richData, let richType = draft.richDataType, !richData.isEmpty {
            richRelPath = try mediaStore.saveRichData(richData, type: richType, hash: contentHash)
        }

        let charCount = draft.plainText?.count ?? 0
        let textBytes = draft.plainText?.utf8.count ?? 0
        let byteSize = max(storedImage?.byteSize ?? 0, textBytes + (draft.richData?.count ?? 0))

        let newItem = ClipboardItem(
            id: UUID(),
            contentHash: contentHash,
            kind: draft.kind,
            plainText: draft.plainText,
            richDataPath: richRelPath,
            richDataType: draft.richDataType,
            imagePath: storedImage?.imageRelativePath,
            thumbPath: storedImage?.thumbRelativePath,
            imageWidth: storedImage?.width,
            imageHeight: storedImage?.height,
            sourceAppName: draft.sourceAppName,
            sourceBundleID: draft.sourceBundleID,
            charCount: charCount,
            byteSize: byteSize,
            createdAt: draft.timestamp,
            updatedAt: draft.timestamp
        )

        let filesToDelete: [String] = try db.sync {
            try db.transaction {
                try db.run(
                    """
                    INSERT INTO clipboard_items (
                        id, content_hash, kind, plain_text, rich_data_path, rich_data_type,
                        image_path, thumb_path, image_width, image_height,
                        source_app_name, source_bundle_id, char_count, byte_size,
                        created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """,
                    bindings: [
                        .text(newItem.id.uuidString),
                        .text(newItem.contentHash),
                        .text(newItem.kind.rawValue),
                        newItem.plainText.map(SQLiteValue.text) ?? .null,
                        newItem.richDataPath.map(SQLiteValue.text) ?? .null,
                        newItem.richDataType.map(SQLiteValue.text) ?? .null,
                        newItem.imagePath.map(SQLiteValue.text) ?? .null,
                        newItem.thumbPath.map(SQLiteValue.text) ?? .null,
                        newItem.imageWidth.map { .integer(Int64($0)) } ?? .null,
                        newItem.imageHeight.map { .integer(Int64($0)) } ?? .null,
                        newItem.sourceAppName.map(SQLiteValue.text) ?? .null,
                        newItem.sourceBundleID.map(SQLiteValue.text) ?? .null,
                        .integer(Int64(newItem.charCount)),
                        .integer(Int64(newItem.byteSize)),
                        .double(now),
                        .double(now)
                    ]
                )

                return try trimOverflowLocked()
            }
        }

        if !filesToDelete.isEmpty {
            mediaStore.deleteFiles(relativePaths: filesToDelete)
        }
        notifyChanged()
        return newItem
    }

    public func touch(id: UUID, at date: Date = Date()) throws {
        try db.sync {
            try db.run(
                "UPDATE clipboard_items SET updated_at = ? WHERE id = ?;",
                bindings: [.double(date.timeIntervalSince1970), .text(id.uuidString)]
            )
        }
        notifyChanged()
    }

    public func fetchItems(
        filter: ClipboardFilter = .all,
        searchQuery: String = "",
        limit: Int = AppConfig.maxHistoryCount,
        offset: Int = 0
    ) throws -> [ClipboardItem] {
        try db.sync {
            var conditions: [String] = []
            var bindings: [SQLiteValue] = []

            if let kind = filter.kind {
                conditions.append("kind = ?")
                bindings.append(.text(kind.rawValue))
            }

            let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedQuery.isEmpty {
                let escaped = Self.escapeLikePattern(trimmedQuery.lowercased())
                let pattern = "%\(escaped)%"
                conditions.append("(LOWER(COALESCE(plain_text, '')) LIKE ? ESCAPE '\\' OR LOWER(COALESCE(source_app_name, '')) LIKE ? ESCAPE '\\')")
                bindings.append(.text(pattern))
                bindings.append(.text(pattern))
            }

            let whereClause = conditions.isEmpty ? "" : "WHERE " + conditions.joined(separator: " AND ")
            let sql = """
                SELECT \(Self.selectColumns)
                FROM clipboard_items
                \(whereClause)
                ORDER BY updated_at DESC, rowid DESC
                LIMIT ? OFFSET ?;
            """
            bindings.append(.integer(Int64(limit)))
            bindings.append(.integer(Int64(offset)))

            return try db.query(sql, bindings: bindings, map: Self.mapRow)
        }
    }

    public func totalCount() throws -> Int {
        try db.sync {
            let counts = try db.query("SELECT COUNT(*) FROM clipboard_items;") { row in
                row.int(at: 0) ?? 0
            }
            return counts.first ?? 0
        }
    }

    public func delete(id: UUID) throws {
        let paths: [String] = try db.sync {
            try db.transaction {
                let targetRows = try db.query(
                    "SELECT image_path, thumb_path, rich_data_path FROM clipboard_items WHERE id = ? LIMIT 1;",
                    bindings: [.text(id.uuidString)]
                ) { row in
                    [row.string(at: 0), row.string(at: 1), row.string(at: 2)].compactMap { $0 }
                }
                try db.run("DELETE FROM clipboard_items WHERE id = ?;", bindings: [.text(id.uuidString)])
                return targetRows.flatMap { $0 }
            }
        }
        if !paths.isEmpty {
            mediaStore.deleteFiles(relativePaths: paths)
        }
        notifyChanged()
    }

    public func clearAll() throws {
        try db.sync {
            try db.run("DELETE FROM clipboard_items;")
            try? db.execute("VACUUM;")
        }
        mediaStore.clearAll()
        notifyChanged()
    }

    private func trimOverflowLocked() throws -> [String] {
        let overflowRows: [(id: String, paths: [String])] = try db.query(
            """
            SELECT id, image_path, thumb_path, rich_data_path
            FROM clipboard_items
            ORDER BY updated_at DESC, rowid DESC
            LIMIT -1 OFFSET ?;
            """,
            bindings: [.integer(Int64(maxCount))]
        ) { row in
            let id = row.string(at: 0) ?? ""
            let paths = [row.string(at: 1), row.string(at: 2), row.string(at: 3)].compactMap { $0 }
            return (id, paths)
        }

        guard !overflowRows.isEmpty else { return [] }

        for entry in overflowRows {
            try db.run("DELETE FROM clipboard_items WHERE id = ?;", bindings: [.text(entry.id)])
        }
        return overflowRows.flatMap(\.paths)
    }

    private func notifyChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.changeSubject.send(())
        }
    }

    private static let selectColumns = """
        id, content_hash, kind, plain_text, rich_data_path, rich_data_type,
        image_path, thumb_path, image_width, image_height,
        source_app_name, source_bundle_id, char_count, byte_size,
        created_at, updated_at
    """

    private static func mapRow(_ row: SQLiteRow) -> ClipboardItem {
        let id = row.string(at: 0).flatMap(UUID.init(uuidString:)) ?? UUID()
        let contentHash = row.string(at: 1) ?? ""
        let kind = row.string(at: 2).flatMap(ClipboardKind.init(rawValue:)) ?? .text
        let plainText = row.string(at: 3)
        let richDataPath = row.string(at: 4)
        let richDataType = row.string(at: 5)
        let imagePath = row.string(at: 6)
        let thumbPath = row.string(at: 7)
        let imageWidth = row.int(at: 8)
        let imageHeight = row.int(at: 9)
        let sourceAppName = row.string(at: 10)
        let sourceBundleID = row.string(at: 11)
        let charCount = row.int(at: 12) ?? 0
        let byteSize = row.int(at: 13) ?? 0
        let createdAt = Date(timeIntervalSince1970: row.double(at: 14) ?? 0)
        let updatedAt = Date(timeIntervalSince1970: row.double(at: 15) ?? 0)

        return ClipboardItem(
            id: id,
            contentHash: contentHash,
            kind: kind,
            plainText: plainText,
            richDataPath: richDataPath,
            richDataType: richDataType,
            imagePath: imagePath,
            thumbPath: thumbPath,
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            charCount: charCount,
            byteSize: byteSize,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func escapeLikePattern(_ query: String) -> String {
        query
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
