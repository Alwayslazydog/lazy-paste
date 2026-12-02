import Foundation
import AppKit
import ImageIO
import UniformTypeIdentifiers

public struct StoredImageResult: Sendable {
    public let imageRelativePath: String
    public let thumbRelativePath: String
    public let width: Int
    public let height: Int
    public let byteSize: Int
}

public final class MediaStore {
    public let baseDirectory: URL
    private let originalsDirectory: URL
    private let thumbsDirectory: URL
    private let richDirectory: URL
    private let fileManager = FileManager.default
    private let thumbCache = NSCache<NSString, NSImage>()

    public init(baseDirectory: URL) throws {
        self.baseDirectory = baseDirectory
        self.originalsDirectory = baseDirectory.appendingPathComponent("media/originals", isDirectory: true)
        self.thumbsDirectory = baseDirectory.appendingPathComponent("media/thumbs", isDirectory: true)
        self.richDirectory = baseDirectory.appendingPathComponent("media/rich", isDirectory: true)

        try fileManager.createDirectory(at: originalsDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: thumbsDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: richDirectory, withIntermediateDirectories: true)

        thumbCache.countLimit = 240
        thumbCache.totalCostLimit = 48 * 1024 * 1024
    }

    public func saveImage(data: Data, hash: String) throws -> StoredImageResult? {
        guard !data.isEmpty, data.count <= AppConfig.maxSingleImageBytes else {
            return nil
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = (properties?[kCGImagePropertyPixelWidth] as? Int) ?? 0
        let height = (properties?[kCGImagePropertyPixelHeight] as? Int) ?? 0

        // Normalize TIFF or oversized raw formats to PNG so storage stays compact and clean.
        let sourceType = CGImageSourceGetType(source) as String?
        let originalData: Data
        let originalExt: String

        if sourceType == UTType.png.identifier {
            originalData = data
            originalExt = "png"
        } else if sourceType == UTType.jpeg.identifier {
            originalData = data
            originalExt = "jpg"
        } else if let encodedPNG = encodeImage(from: source, utType: UTType.png.identifier as CFString, quality: nil) {
            originalData = encodedPNG
            originalExt = "png"
        } else {
            originalData = data
            originalExt = "png"
        }

        let shortHash = String(hash.prefix(32))
        let origRelPath = "media/originals/\(shortHash).\(originalExt)"
        let origURL = resolveURL(relativePath: origRelPath)
        if !fileManager.fileExists(atPath: origURL.path) {
            try originalData.write(to: origURL, options: .atomic)
        }

        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: AppConfig.thumbnailMaxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]

        var resolvedWidth = width
        var resolvedHeight = height
        let thumbRelPath: String

        if let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) {
            if resolvedWidth == 0 || resolvedHeight == 0 {
                resolvedWidth = cgThumb.width
                resolvedHeight = cgThumb.height
            }
            let hasAlpha = hasAlphaChannel(cgThumb)
            let thumbExt = hasAlpha ? "png" : "jpg"
            thumbRelPath = "media/thumbs/\(shortHash).\(thumbExt)"
            let thumbURL = resolveURL(relativePath: thumbRelPath)

            if !fileManager.fileExists(atPath: thumbURL.path) {
                let uti = hasAlpha ? (UTType.png.identifier as CFString) : (UTType.jpeg.identifier as CFString)
                if let thumbData = encodeCGImage(cgThumb, utType: uti, quality: hasAlpha ? nil : 0.84) {
                    try thumbData.write(to: thumbURL, options: .atomic)
                } else {
                    try originalData.write(to: thumbURL, options: .atomic)
                }
            }
        } else {
            thumbRelPath = origRelPath
        }

        return StoredImageResult(
            imageRelativePath: origRelPath,
            thumbRelativePath: thumbRelPath,
            width: resolvedWidth,
            height: resolvedHeight,
            byteSize: originalData.count
        )
    }

    public func saveRichData(_ data: Data, type: String, hash: String) throws -> String {
        let shortHash = String(hash.prefix(32))
        let ext: String
        switch type {
        case "rtfd": ext = "rtfd"
        case "rtf": ext = "rtf"
        case "html": ext = "html"
        default: ext = "dat"
        }
        let relPath = "media/rich/\(shortHash).\(ext)"
        let url = resolveURL(relativePath: relPath)
        if !fileManager.fileExists(atPath: url.path) {
            try data.write(to: url, options: .atomic)
        }
        return relPath
    }

    public func resolveURL(relativePath: String) -> URL {
        baseDirectory.appendingPathComponent(relativePath)
    }

    public func loadData(relativePath: String) -> Data? {
        try? Data(contentsOf: resolveURL(relativePath: relativePath))
    }

    public func loadThumbnailImage(relativePath: String) -> NSImage? {
        let key = relativePath as NSString
        if let cached = thumbCache.object(forKey: key) {
            return cached
        }
        let url = resolveURL(relativePath: relativePath)
        guard let image = NSImage(contentsOf: url) else {
            return nil
        }
        let cost = Int(image.size.width * image.size.height * 4)
        thumbCache.setObject(image, forKey: key, cost: max(cost, 1024))
        return image
    }

    public func deleteFiles(relativePaths: [String]) {
        for path in Set(relativePaths) where !path.isEmpty {
            thumbCache.removeObject(forKey: path as NSString)
            let url = resolveURL(relativePath: path)
            try? fileManager.removeItem(at: url)
        }
    }

    public func clearAll() {
        thumbCache.removeAllObjects()
        for dir in [originalsDirectory, thumbsDirectory, richDirectory] {
            if let files = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                for file in files {
                    try? fileManager.removeItem(at: file)
                }
            }
        }
    }

    private func encodeImage(from source: CGImageSource, utType: CFString, quality: CGFloat?) -> Data? {
        guard let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }
        return encodeCGImage(cgImage, utType: utType, quality: quality)
    }

    private func encodeCGImage(_ cgImage: CGImage, utType: CFString, quality: CGFloat?) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, utType, 1, nil) else {
            return nil
        }
        if let quality {
            let options = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
            CGImageDestinationAddImage(destination, cgImage, options)
        } else {
            CGImageDestinationAddImage(destination, cgImage, nil)
        }
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return output as Data
    }

    private func hasAlphaChannel(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .first, .last, .premultipliedFirst, .premultipliedLast, .alphaOnly:
            return true
        default:
            return false
        }
    }
}
