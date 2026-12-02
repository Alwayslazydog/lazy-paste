import Foundation
import AppKit
import LazyPasteCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private var store: ClipboardStore!
    private var monitor: ClipboardMonitor!
    private var statusBarController: StatusBarController!
    private var hotKeyManager: HotKeyManager!
    private var historyPanelController: FloatingHistoryPanelController!
    private var preferencesController: PreferencesWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        if hasExistingRunningInstance() {
            NSApp.terminate(nil)
            return
        }

        // Menu-bar only app (no Dock icon, stays unobtrusive)
        NSApp.setActivationPolicy(.accessory)

        do {
            store = try ClipboardStore()
        } catch {
            presentFatalError(error)
            NSApp.terminate(nil)
            return
        }

        monitor = ClipboardMonitor(store: store, settings: settings)
        monitor.start()

        historyPanelController = FloatingHistoryPanelController(store: store, settings: settings)
        historyPanelController.onItemChosen = { [weak self] item, _ in
            guard let self else { return }
            PasteService.copyToClipboard(item: item, store: self.store, monitor: self.monitor)
        }
        historyPanelController.onRequestClearAll = { [weak self] in
            self?.confirmAndClearHistory()
        }

        preferencesController = PreferencesWindowController(
            settings: settings,
            store: store,
            onClearAll: { [weak self] in
                self?.confirmAndClearHistory()
            }
        )

        statusBarController = StatusBarController(store: store, settings: settings)
        statusBarController.onToggleHistory = { [weak self] in
            self?.historyPanelController.toggle()
        }
        statusBarController.onClearHistory = { [weak self] in
            self?.confirmAndClearHistory()
        }
        statusBarController.onOpenPreferences = { [weak self] in
            self?.historyPanelController.hide()
            self?.preferencesController.show()
        }
        statusBarController.onQuit = {
            NSApp.terminate(nil)
        }

        hotKeyManager = HotKeyManager()
        hotKeyManager.onTrigger = { [weak self] in
            self?.historyPanelController.toggle()
        }
        hotKeyManager.register(settings.hotKey)

        settings.onHotKeyChanged = { [weak self] newHotKey in
            self?.hotKeyManager.register(newHotKey)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
        hotKeyManager?.unregister()
    }

    private func confirmAndClearHistory() {
        let count = (try? store.totalCount()) ?? 0
        guard count > 0 else { return }

        historyPanelController.hide()
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "清空全部剪贴板历史？"
        alert.informativeText = "将永久删除已保存的 \(count) 条文本与图片记录，此操作无法撤销。"
        alert.addButton(withTitle: "清空全部")
        alert.addButton(withTitle: "取消")
        if let destructive = alert.buttons.first {
            destructive.hasDestructiveAction = true
        }

        if alert.runModal() == .alertFirstButtonReturn {
            try? store.clearAll()
        }
    }

    private func hasExistingRunningInstance() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else {
            return false
        }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        return running.count > 1
    }

    private func presentFatalError(_ error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "\(AppConfig.appName) 初始化失败"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
