import Foundation
import AppKit
import SwiftUI
import LazyPasteCore

private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class FloatingHistoryPanelController: NSObject {
    private let panel: KeyablePanel
    private let viewModel: HistoryPanelViewModel
    private let settings: AppSettings

    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var isVisibleState = false

    var onItemChosen: ((ClipboardItem, NSRunningApplication?) -> Void)?
    var onRequestClearAll: (() -> Void)?

    init(store: ClipboardStore, settings: AppSettings) {
        self.settings = settings
        self.viewModel = HistoryPanelViewModel(store: store, settings: settings)

        let initialRect = NSRect(x: 0, y: 0, width: 840, height: 570)
        self.panel = KeyablePanel(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()

        configurePanel()
        bindViewModel()
    }

    deinit {
        removeEventMonitors()
    }

    var isVisible: Bool {
        isVisibleState && panel.isVisible
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        previousApp = NSWorkspace.shared.frontmostApplication
        viewModel.prepareForPresentation()
        positionOnActiveScreen()

        isVisibleState = true
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        NSApp.activate(ignoringOtherApps: true)

        installEventMonitors()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.17
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }

        DispatchQueue.main.async { [weak self] in
            self?.viewModel.isPresented = true
        }
    }

    func hide(restorePreviousApp: Bool = false, completion: (() -> Void)? = nil) {
        guard isVisibleState || panel.isVisible else {
            completion?()
            return
        }

        isVisibleState = false
        removeEventMonitors()
        viewModel.isPresented = false

        let targetApp = restorePreviousApp ? previousApp : nil

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.panel.orderOut(nil)
            if let targetApp, targetApp.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                targetApp.activate(options: [])
            }
            completion?()
        })
    }

    private func configurePanel() {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .transient,
            .ignoresCycle
        ]

        let rootView = HistoryPanelView(viewModel: viewModel, settings: settings)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView
    }

    private func bindViewModel() {
        viewModel.onSelectItem = { [weak self] item in
            guard let self else { return }
            let targetApp = self.previousApp
            let shouldAutoPaste = self.settings.autoPasteEnabled && PasteService.isAccessibilityTrusted()
            self.onItemChosen?(item, targetApp)

            let delay: TimeInterval = shouldAutoPaste ? 0.08 : 0.28
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.hide(restorePreviousApp: shouldAutoPaste) {
                    if shouldAutoPaste {
                        PasteService.triggerPasteKeystrokeIfAllowed()
                    }
                }
            }
        }

        viewModel.onRequestClose = { [weak self] in
            self?.hide()
        }

        viewModel.onRequestClearAll = { [weak self] in
            self?.onRequestClearAll?()
        }
    }

    private func positionOnActiveScreen() {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = screen?.visibleFrame else { return }

        let targetWidth = min(840, max(620, visible.width * 0.62))
        let targetHeight = min(580, max(440, visible.height * 0.66))

        let originX = visible.midX - targetWidth / 2
        // Slightly above vertical center (Spotlight-like balanced optical alignment)
        let originY = visible.minY + (visible.height - targetHeight) * 0.58

        let frame = NSRect(x: round(originX), y: round(originY), width: round(targetWidth), height: round(targetHeight))
        panel.setFrame(frame, display: true)
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.isVisible else { return }
            let location = NSEvent.mouseLocation
            if !self.panel.frame.contains(location) {
                self.hide()
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            return self.handleLocalKeyEvent(event)
        }
    }

    private func removeEventMonitors() {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }

    private func handleLocalKeyEvent(_ event: NSEvent) -> NSEvent? {
        let keyCode = event.keyCode
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        switch keyCode {
        case 53: // Escape
            if !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
            } else {
                hide()
            }
            return nil

        case 36, 76: // Return / Keypad Enter
            viewModel.selectCurrentItem()
            return nil

        case 126: // Up arrow
            viewModel.moveSelection(delta: -3)
            return nil

        case 125: // Down arrow
            viewModel.moveSelection(delta: 3)
            return nil

        case 123: // Left arrow
            if viewModel.searchQuery.isEmpty {
                viewModel.moveSelection(delta: -1)
                return nil
            }
            return event

        case 124: // Right arrow
            if viewModel.searchQuery.isEmpty {
                viewModel.moveSelection(delta: 1)
                return nil
            }
            return event

        case 51 where flags.contains(.command): // Command + Backspace
            viewModel.deleteSelectedItem()
            return nil

        default:
            return event
        }
    }
}
