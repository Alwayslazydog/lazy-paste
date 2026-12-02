import Foundation
import AppKit
import Combine
import LazyPasteCore

final class StatusBarController: NSObject {
    private let statusItem: NSStatusItem
    private let store: ClipboardStore
    private let settings: AppSettings
    private var cancellables = Set<AnyCancellable>()

    var onToggleHistory: (() -> Void)?
    var onClearHistory: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onQuit: (() -> Void)?

    init(store: ClipboardStore, settings: AppSettings) {
        self.store = store
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureButton()
        bindSettings()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleStatusBarClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "\(AppConfig.appName) — 剪贴板历史（左键打开，右键菜单）"
        updateIcon()
    }

    private func bindSettings() {
        settings.$isMonitoringPaused
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateIcon()
            }
            .store(in: &cancellables)
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let symbolName = settings.isMonitoringPaused ? "clipboard" : "doc.on.clipboard"
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: AppConfig.appName)?
            .withSymbolConfiguration(config) {
            image.isTemplate = true
            button.image = image
            button.alphaValue = settings.isMonitoringPaused ? 0.55 : 1.0
        } else {
            button.title = "LP"
        }
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            onToggleHistory?()
            return
        }

        let isRightClick = event.type == .rightMouseUp ||
            (event.type == .leftMouseUp && event.modifierFlags.contains(.control))

        if isRightClick {
            presentContextMenu()
        } else {
            onToggleHistory?()
        }
    }

    private func presentContextMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // Open History
        let openItem = NSMenuItem(
            title: "打开剪贴板历史  \(settings.hotKey.displayString)",
            action: #selector(openHistoryAction),
            keyEquivalent: ""
        )
        openItem.target = self
        openItem.image = NSImage(systemSymbolName: "rectangle.grid.2x2", accessibilityDescription: nil)
        menu.addItem(openItem)

        // Count Status
        let count = (try? store.totalCount()) ?? 0
        let statusLine = settings.isMonitoringPaused
            ? "已暂停监听 · 共 \(count) / \(AppConfig.maxHistoryCount) 条"
            : "监听中 · 已记录 \(count) / \(AppConfig.maxHistoryCount) 条"
        let countItem = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        countItem.isEnabled = false
        menu.addItem(countItem)

        menu.addItem(.separator())

        // Pause / Resume
        let pauseTitle = settings.isMonitoringPaused ? "恢复剪贴板监听" : "暂停剪贴板监听"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(togglePauseAction), keyEquivalent: "")
        pauseItem.target = self
        pauseItem.image = NSImage(
            systemSymbolName: settings.isMonitoringPaused ? "play.circle" : "pause.circle",
            accessibilityDescription: nil
        )
        menu.addItem(pauseItem)

        // Clear History
        let clearItem = NSMenuItem(title: "清空全部历史…", action: #selector(clearHistoryAction), keyEquivalent: "")
        clearItem.target = self
        clearItem.isEnabled = count > 0
        clearItem.image = NSImage(systemSymbolName: "trash", accessibilityDescription: nil)
        menu.addItem(clearItem)

        menu.addItem(.separator())

        // Preferences
        let prefItem = NSMenuItem(title: "偏好设置…", action: #selector(openPreferencesAction), keyEquivalent: ",")
        prefItem.target = self
        prefItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(prefItem)

        // Quit
        let quitItem = NSMenuItem(title: "退出 \(AppConfig.appName)", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        // Detach immediately so subsequent left clicks fire handleStatusBarClick
        DispatchQueue.main.async { [weak self] in
            self?.statusItem.menu = nil
        }
    }

    @objc private func openHistoryAction() {
        onToggleHistory?()
    }

    @objc private func togglePauseAction() {
        settings.isMonitoringPaused.toggle()
    }

    @objc private func clearHistoryAction() {
        onClearHistory?()
    }

    @objc private func openPreferencesAction() {
        onOpenPreferences?()
    }

    @objc private func quitAction() {
        onQuit?()
    }
}
