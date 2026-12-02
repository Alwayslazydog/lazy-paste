import XCTest
import AppKit
@testable import LazyPasteCore

final class PrivacyFilterTests: XCTestCase {
    func testIgnoresConcealedAndTransientPasteboardTypes() {
        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                types: [.string, NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")],
                sourceBundleID: "com.apple.Safari",
                ignorePasswordManagers: true
            )
        )

        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                types: [.string, NSPasteboard.PasteboardType("org.nspasteboard.TransientType")],
                sourceBundleID: "com.apple.Notes",
                ignorePasswordManagers: true
            )
        )
    }

    func testIgnoresKnownPasswordManagers() {
        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                types: [.string],
                sourceBundleID: "com.1password.1password",
                ignorePasswordManagers: true
            )
        )

        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                types: [.string],
                sourceBundleID: "com.apple.Passwords",
                ignorePasswordManagers: true
            )
        )

        XCTAssertFalse(
            PrivacyFilter.shouldIgnore(
                types: [.string],
                sourceBundleID: "com.apple.dt.Xcode",
                ignorePasswordManagers: true
            )
        )
    }

    func testDefaultHotKeyIsCommandShiftN() {
        let hotKey = HotKeyConfig.defaultHotKey
        XCTAssertEqual(hotKey.keyCode, 45)
        XCTAssertEqual(hotKey.modifiers, HotKeyConfig.carbonCmdKey | HotKeyConfig.carbonShiftKey)
        XCTAssertEqual(hotKey.displayString, "⇧⌘N")
    }
}
