import Foundation
import AppKit
import UniformTypeIdentifiers

public final class ClipboardMonitor {
    private let pasteboard: NSPasteboard
    private let store: ClipboardStore
    private let settings: AppSettings

    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoredChangeCount: Int?
    private let processingQueue = DispatchQueue(label: "io.lazypaste.monitor", qos: .utility)

    public init(
        store: ClipboardStore,
        settings: AppSettings,
        pasteboard: NSPasteboard = .general
    ) {
        self.store = store
        self.settings = settings
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
    }

    deinit {
        stop()
    }

    public func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: AppConfig.pollIntervalSeconds, repeats: true) { [weak self] _ in
            self?.pollPasteboard()
        }
        timer.tolerance = 0.08
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    public func acknowledgeSelfChange(changeCount: Int) {
        ignoredChangeCount = changeCount
        lastChangeCount = changeCount
    }

    public func pollPasteboard() {
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if let ignored = ignoredChangeCount, ignored == currentCount {
            ignoredChangeCount = nil
            return
        }

        guard !settings.isMonitoringPaused else { return }

        let types = pasteboard.types ?? []
        guard !types.isEmpty else { return }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let sourceBundleID = frontApp?.bundleIdentifier
        let sourceAppName = frontApp?.localizedName

        if PrivacyFilter.shouldIgnore(
            types: types,
            sourceBundleID: sourceBundleID,
            ignorePasswordManagers: settings.ignorePasswordManagers
        ) {
            return
        }

        guard let draft = extractDraft(
            from: pasteboard,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID
        ) else {
            return
        }

        processingQueue.async { [weak self] in
            guard let self else { return }
            _ = try? self.store.save(draft: draft)
        }
    }

    private func extractDraft(
        from pasteboard: NSPasteboard,
        sourceAppName: String?,
        sourceBundleID: String?
    ) -> ClipboardDraft? {
        let plainText = pasteboard.string(forType: .string)
        let meaningfulText = plainText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? plainText : nil

        // Rich formats
        var richData: Data?
        var richType: String?
        if let rtfd = pasteboard.data(forType: .rtfd), !rtfd.isEmpty {
            richData = rtfd
            richType = "rtfd"
        } else if let rtf = pasteboard.data(forType: .rtf), !rtf.isEmpty {
            richData = rtf
            richType = "rtf"
        } else if let html = pasteboard.data(forType: .html), !html.isEmpty {
            richData = html
            richType = "html"
        }

        // Direct image payload on pasteboard
        var imageData: Data? = extractDirectImageData(from: pasteboard)

        // Single image file copied from Finder
        if imageData == nil {
            imageData = extractImageFromFileURL(from: pasteboard)
        }

        // Embedded image inside RTFD (e.g. copied text+image from Notes, Pages, Safari)
        if imageData == nil, richType == "rtfd", let rtfd = richData {
            imageData = extractFirstImageFromRTFD(rtfd)
        }

        // Inline base64 data URI image inside HTML
        if imageData == nil, richType == "html", let html = richData {
            imageData = extractInlineImageFromHTML(html)
        }

        let hasText = meaningfulText != nil
        let hasImage = imageData != nil

        // Avoid recording Finder file name as text if user copied a standalone image file
        let copiedFileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        let isSingleCopiedImageFile = hasImage && (copiedFileURLs?.count == 1)

        if hasImage && hasText && !isSingleCopiedImageFile {
            return ClipboardDraft(
                kind: .rich,
                plainText: meaningfulText,
                imageData: imageData,
                richData: richData,
                richDataType: richType,
                sourceAppName: sourceAppName,
                sourceBundleID: sourceBundleID
            )
        }

        if hasImage {
            return ClipboardDraft(
                kind: .image,
                plainText: nil,
                imageData: imageData,
                richData: nil,
                richDataType: nil,
                sourceAppName: sourceAppName,
                sourceBundleID: sourceBundleID
            )
        }

        if hasText {
            return ClipboardDraft(
                kind: .text,
                plainText: meaningfulText,
                imageData: nil,
                richData: richData,
                richDataType: richType,
                sourceAppName: sourceAppName,
                sourceBundleID: sourceBundleID
            )
        }

        return nil
    }

    private func extractDirectImageData(from pasteboard: NSPasteboard) -> Data? {
        let candidateTypes: [NSPasteboard.PasteboardType] = [
            .png,
            NSPasteboard.PasteboardType(UTType.jpeg.identifier),
            NSPasteboard.PasteboardType(UTType.heic.identifier),
            .tiff
        ]
        for type in candidateTypes {
            if let data = pasteboard.data(forType: type),
               !data.isEmpty,
               data.count <= AppConfig.maxSingleImageBytes {
                return data
            }
        }
        return nil
    }

    private func extractImageFromFileURL(from pasteboard: NSPasteboard) -> Data? {
        guard let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL],
              urls.count == 1,
              let url = urls.first,
              url.isFileURL else {
            return nil
        }

        guard let values = try? url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey]),
              let contentType = values.contentType,
              contentType.conforms(to: .image),
              let fileSize = values.fileSize,
              fileSize > 0,
              fileSize <= AppConfig.maxSingleImageBytes else {
            return nil
        }

        return try? Data(contentsOf: url)
    }

    private func extractFirstImageFromRTFD(_ data: Data) -> Data? {
        guard let attributed = NSAttributedString(rtfd: data, documentAttributes: nil) else {
            return nil
        }
        var found: Data?
        let range = NSRange(location: 0, length: attributed.length)
        attributed.enumerateAttribute(.attachment, in: range, options: []) { value, _, stop in
            guard let attachment = value as? NSTextAttachment else { return }
            if let wrapperData = attachment.fileWrapper?.regularFileContents, !wrapperData.isEmpty {
                found = wrapperData
                stop.pointee = true
            } else if let image = attachment.image, let tiff = image.tiffRepresentation {
                found = tiff
                stop.pointee = true
            }
        }
        return found
    }

    private func extractInlineImageFromHTML(_ data: Data) -> Data? {
        guard let html = String(data: data, encoding: .utf8) else { return nil }
        guard let range = html.range(of: #"data:image/(?:png|jpeg|jpg|webp|gif);base64,[A-Za-z0-9+/=]+"#, options: .regularExpression) else {
            return nil
        }
        let match = String(html[range])
        guard let commaIndex = match.firstIndex(of: ",") else { return nil }
        let base64String = String(match[match.index(after: commaIndex)...])
        guard let decoded = Data(base64Encoded: base64String),
              decoded.count <= AppConfig.maxSingleImageBytes else {
            return nil
        }
        return decoded
    }
}
