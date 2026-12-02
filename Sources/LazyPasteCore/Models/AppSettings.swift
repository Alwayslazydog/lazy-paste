import Foundation
import AppKit

public enum AppConfig {
    public static let appName = "LazyPaste"
    public static let bundleIdentifier = "io.lazypaste.app"
    public static let appVersion = "1.0.0"
    public static let maxHistoryCount = 1608
    public static let thumbnailMaxPixelSize = 520
    public static let maxSingleImageBytes = 32 * 1024 * 1024
    public static let pollIntervalSeconds: TimeInterval = 0.35

    public static var defaultStorageDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent(appName, isDirectory: true)
    }
}

/// Carbon-compatible global hotkey representation.
/// Default: Command + Shift + N (keyCode 45, cmdKey 256 | shiftKey 512).
public struct HotKeyConfig: Codable, Equatable, Hashable, Sendable {
    public static let carbonCmdKey: UInt32 = 256
    public static let carbonShiftKey: UInt32 = 512
    public static let carbonOptionKey: UInt32 = 2048
    public static let carbonControlKey: UInt32 = 4096

    public var keyCode: UInt32
    public var modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static let defaultHotKey = HotKeyConfig(
        keyCode: 45, // kVK_ANSI_N
        modifiers: carbonCmdKey | carbonShiftKey
    )

    public static let presets: [(label: String, config: HotKeyConfig)] = [
        ("⌘ ⇧ N（默认）", .defaultHotKey),
        ("⌘ ⇧ V", HotKeyConfig(keyCode: 9, modifiers: carbonCmdKey | carbonShiftKey)),
        ("⌥ ⇧ V", HotKeyConfig(keyCode: 9, modifiers: carbonOptionKey | carbonShiftKey)),
        ("⌘ ⌥ V", HotKeyConfig(keyCode: 9, modifiers: carbonCmdKey | carbonOptionKey)),
        ("⌃ ⇧ N", HotKeyConfig(keyCode: 45, modifiers: carbonControlKey | carbonShiftKey))
    ]

    public var displayString: String {
        var parts: [String] = []
        if modifiers & Self.carbonControlKey != 0 { parts.append("⌃") }
        if modifiers & Self.carbonOptionKey != 0 { parts.append("⌥") }
        if modifiers & Self.carbonShiftKey != 0 { parts.append("⇧") }
        if modifiers & Self.carbonCmdKey != 0 { parts.append("⌘") }
        parts.append(Self.keyName(for: keyCode))
        return parts.joined()
    }

    public static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= carbonCmdKey }
        if flags.contains(.shift) { result |= carbonShiftKey }
        if flags.contains(.option) { result |= carbonOptionKey }
        if flags.contains(.control) { result |= carbonControlKey }
        return result
    }

    public static func keyName(for keyCode: UInt32) -> String {
        switch keyCode {
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 22: return "6"
        case 23: return "5"
        case 24: return "="
        case 25: return "9"
        case 26: return "7"
        case 27: return "-"
        case 28: return "8"
        case 29: return "0"
        case 30: return "]"
        case 31: return "O"
        case 32: return "U"
        case 33: return "["
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 39: return "'"
        case 40: return "K"
        case 41: return ";"
        case 42: return "\\"
        case 43: return ","
        case 44: return "/"
        case 45: return "N"
        case 46: return "M"
        case 47: return "."
        case 49: return "Space"
        case 50: return "`"
        default: return "#\(keyCode)"
        }
    }
}

public final class AppSettings: ObservableObject {
    private enum Keys {
        static let autoPasteEnabled = "lazypaste.autoPasteEnabled"
        static let isMonitoringPaused = "lazypaste.isMonitoringPaused"
        static let ignorePasswordManagers = "lazypaste.ignorePasswordManagers"
        static let hotKeyKeyCode = "lazypaste.hotKey.keyCode"
        static let hotKeyModifiers = "lazypaste.hotKey.modifiers"
    }

    private let defaults: UserDefaults

    @Published public var autoPasteEnabled: Bool {
        didSet { defaults.set(autoPasteEnabled, forKey: Keys.autoPasteEnabled) }
    }

    @Published public var isMonitoringPaused: Bool {
        didSet { defaults.set(isMonitoringPaused, forKey: Keys.isMonitoringPaused) }
    }

    @Published public var ignorePasswordManagers: Bool {
        didSet { defaults.set(ignorePasswordManagers, forKey: Keys.ignorePasswordManagers) }
    }

    @Published public var hotKey: HotKeyConfig {
        didSet {
            defaults.set(Int(hotKey.keyCode), forKey: Keys.hotKeyKeyCode)
            defaults.set(Int(hotKey.modifiers), forKey: Keys.hotKeyModifiers)
            onHotKeyChanged?(hotKey)
        }
    }

    public var onHotKeyChanged: ((HotKeyConfig) -> Void)?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.autoPasteEnabled = defaults.object(forKey: Keys.autoPasteEnabled) as? Bool ?? false
        self.isMonitoringPaused = defaults.object(forKey: Keys.isMonitoringPaused) as? Bool ?? false
        self.ignorePasswordManagers = defaults.object(forKey: Keys.ignorePasswordManagers) as? Bool ?? true

        if let storedKeyCode = defaults.object(forKey: Keys.hotKeyKeyCode) as? Int,
           let storedModifiers = defaults.object(forKey: Keys.hotKeyModifiers) as? Int,
           storedModifiers != 0 {
            self.hotKey = HotKeyConfig(keyCode: UInt32(storedKeyCode), modifiers: UInt32(storedModifiers))
        } else {
            self.hotKey = .defaultHotKey
        }
    }
}
