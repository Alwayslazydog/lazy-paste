import Foundation
import AppKit
import ApplicationServices

public enum PasteService {
    @discardableResult
    public static func copyToClipboard(
        item: ClipboardItem,
        store: ClipboardStore,
        monitor: ClipboardMonitor?,
        pasteboard: NSPasteboard = .general
    ) -> Bool {
        pasteboard.clearContents()

        var wroteAnything = false

        // Restore image if present
        if let imagePath = item.imagePath,
           let imageData = store.mediaStore.loadData(relativePath: imagePath) {
            if let nsImage = NSImage(data: imageData) {
                pasteboard.writeObjects([nsImage])
                wroteAnything = true
            }
            if imagePath.hasSuffix(".png") {
                pasteboard.setData(imageData, forType: .png)
                wroteAnything = true
            }
        }

        // Restore rich data if present
        if let richPath = item.richDataPath,
           let richType = item.richDataType,
           let richData = store.mediaStore.loadData(relativePath: richPath) {
            switch richType {
            case "rtfd":
                pasteboard.setData(richData, forType: .rtfd)
                wroteAnything = true
            case "rtf":
                pasteboard.setData(richData, forType: .rtf)
                wroteAnything = true
            case "html":
                pasteboard.setData(richData, forType: .html)
                wroteAnything = true
            default:
                break
            }
        }

        // Restore plain text if present
        if let text = item.plainText, !text.isEmpty {
            pasteboard.setString(text, forType: .string)
            wroteAnything = true
        }

        if wroteAnything {
            monitor?.acknowledgeSelfChange(changeCount: pasteboard.changeCount)
            try? store.touch(id: item.id)
        }
        return wroteAnything
    }

    public static func isAccessibilityTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    public static func requestAccessibilityPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public static func triggerPasteKeystrokeIfAllowed() {
        guard AXIsProcessTrusted() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
            let keyCodeV: CGKeyCode = 9
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: true)
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: false)
            keyDown?.flags = .maskCommand
            keyUp?.flags = .maskCommand
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
}
