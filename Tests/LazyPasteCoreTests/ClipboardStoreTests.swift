import XCTest
@testable import LazyPasteCore

final class ClipboardStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LazyPasteTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testExact1608CapacityTrimming() throws {
        let store = try ClipboardStore(storageDirectory: tempDir, maxCount: AppConfig.maxHistoryCount)
        XCTAssertEqual(AppConfig.maxHistoryCount, 1608)

        let baseTime = Date(timeIntervalSince1970: 1_700_000_000)
        for i in 1...1615 {
            let draft = ClipboardDraft(
                kind: .text,
                plainText: "Clipboard entry #\(i)",
                sourceAppName: "Notes",
                timestamp: baseTime.addingTimeInterval(Double(i))
            )
            try store.save(draft: draft)
        }

        XCTAssertEqual(try store.totalCount(), 1608)

        let items = try store.fetchItems(limit: 2000)
        XCTAssertEqual(items.count, 1608)
        XCTAssertEqual(items.first?.plainText, "Clipboard entry #1615")
        XCTAssertEqual(items.last?.plainText, "Clipboard entry #8")
    }

    func testDeduplicationBumpsExistingItemToTop() throws {
        let store = try ClipboardStore(storageDirectory: tempDir)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        try store.save(draft: ClipboardDraft(kind: .text, plainText: "First", sourceAppName: "Safari", timestamp: t0))
        try store.save(draft: ClipboardDraft(kind: .text, plainText: "Second", sourceAppName: "Xcode", timestamp: t0.addingTimeInterval(10)))
        try store.save(draft: ClipboardDraft(kind: .text, plainText: "First", sourceAppName: "Terminal", timestamp: t0.addingTimeInterval(20)))

        XCTAssertEqual(try store.totalCount(), 2)
        let items = try store.fetchItems()
        XCTAssertEqual(items.map(\.plainText), ["First", "Second"])
        XCTAssertEqual(items.first?.sourceAppName, "Terminal")
    }

    func testPersistenceAcrossReopen() throws {
        do {
            let store = try ClipboardStore(storageDirectory: tempDir)
            try store.save(draft: ClipboardDraft(kind: .text, plainText: "持久化测试内容", sourceAppName: "WeChat"))
        }

        let reopened = try ClipboardStore(storageDirectory: tempDir)
        XCTAssertEqual(try reopened.totalCount(), 1)
        let items = try reopened.fetchItems()
        XCTAssertEqual(items.first?.plainText, "持久化测试内容")
        XCTAssertEqual(items.first?.sourceAppName, "WeChat")
    }

    func testSearchAndFilterWithChineseAndSpecialChars() throws {
        let store = try ClipboardStore(storageDirectory: tempDir)
        let png = TestImageFactory.makePNGData(width: 64, height: 64, red: 0.2, green: 0.6, blue: 0.9)

        try store.save(draft: ClipboardDraft(kind: .text, plainText: "LazyPaste 100% 开源免费", sourceAppName: "Notes"))
        try store.save(draft: ClipboardDraft(kind: .image, imageData: png, sourceAppName: "Preview"))
        try store.save(draft: ClipboardDraft(kind: .rich, plainText: "带图的笔记说明", imageData: png, sourceAppName: "Notion"))

        XCTAssertEqual(try store.fetchItems(filter: .all).count, 3)
        XCTAssertEqual(try store.fetchItems(filter: .text).count, 1)
        XCTAssertEqual(try store.fetchItems(filter: .image).count, 1)
        XCTAssertEqual(try store.fetchItems(filter: .rich).count, 1)

        let chineseSearch = try store.fetchItems(searchQuery: "开源")
        XCTAssertEqual(chineseSearch.count, 1)
        XCTAssertEqual(chineseSearch.first?.plainText, "LazyPaste 100% 开源免费")

        // Ensure '%' in query is escaped and not treated as wildcard matching everything
        let percentSearch = try store.fetchItems(searchQuery: "100%")
        XCTAssertEqual(percentSearch.count, 1)

        let appSearch = try store.fetchItems(searchQuery: "notion")
        XCTAssertEqual(appSearch.count, 1)
    }

    func testDeleteAndClearAllCleanUpDatabaseAndMedia() throws {
        let store = try ClipboardStore(storageDirectory: tempDir)
        let png1 = TestImageFactory.makePNGData(width: 120, height: 80, red: 0.9, green: 0.2, blue: 0.2)
        let png2 = TestImageFactory.makePNGData(width: 120, height: 80, red: 0.2, green: 0.8, blue: 0.3)

        let item1 = try store.save(draft: ClipboardDraft(kind: .image, imageData: png1))
        let item2 = try store.save(draft: ClipboardDraft(kind: .image, imageData: png2))

        let orig1 = try XCTUnwrap(item1.imagePath)
        let thumb1 = try XCTUnwrap(item1.thumbPath)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: orig1).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: thumb1).path))

        try store.delete(id: item1.id)
        XCTAssertEqual(try store.totalCount(), 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: orig1).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: thumb1).path))

        let orig2 = try XCTUnwrap(item2.imagePath)
        try store.clearAll()
        XCTAssertEqual(try store.totalCount(), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: orig2).path))
    }
}
