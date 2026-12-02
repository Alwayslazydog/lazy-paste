import XCTest
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import LazyPasteCore

enum TestImageFactory {
    static func makePNGData(width: Int, height: Int, red: CGFloat, green: CGFloat, blue: CGFloat) -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )!
        ctx.setFillColor(red: red, green: green, blue: blue, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let cgImage = ctx.makeImage()!

        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, cgImage, nil)
        CGImageDestinationFinalize(dest)
        return out as Data
    }
}

final class MediaStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LazyPasteMediaTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testThumbnailGenerationAndOverflowMediaCleanup() throws {
        let store = try ClipboardStore(storageDirectory: tempDir, maxCount: 2)
        let largePNG = TestImageFactory.makePNGData(width: 1400, height: 900, red: 0.1, green: 0.4, blue: 0.8)
        let png2 = TestImageFactory.makePNGData(width: 400, height: 300, red: 0.8, green: 0.4, blue: 0.1)
        let png3 = TestImageFactory.makePNGData(width: 300, height: 300, red: 0.3, green: 0.7, blue: 0.4)

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let first = try store.save(draft: ClipboardDraft(kind: .image, imageData: largePNG, timestamp: t0))
        XCTAssertEqual(first.imageWidth, 1400)
        XCTAssertEqual(first.imageHeight, 900)

        let thumbPath = try XCTUnwrap(first.thumbPath)
        let thumbImage = try XCTUnwrap(store.mediaStore.loadThumbnailImage(relativePath: thumbPath))
        XCTAssertLessThanOrEqual(max(thumbImage.size.width, thumbImage.size.height), CGFloat(AppConfig.thumbnailMaxPixelSize + 1))

        // Insert 2 more images -> exceeds maxCount 2 -> first image's files should be purged
        _ = try store.save(draft: ClipboardDraft(kind: .image, imageData: png2, timestamp: t0.addingTimeInterval(5)))
        _ = try store.save(draft: ClipboardDraft(kind: .image, imageData: png3, timestamp: t0.addingTimeInterval(10)))

        XCTAssertEqual(try store.totalCount(), 2)
        let firstOrig = try XCTUnwrap(first.imagePath)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: firstOrig).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.mediaStore.resolveURL(relativePath: thumbPath).path))
    }
}
