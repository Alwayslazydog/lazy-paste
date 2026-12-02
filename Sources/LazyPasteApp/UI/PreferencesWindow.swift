import Foundation
import AppKit
import SwiftUI
import LazyPasteCore

final class PreferencesWindowController {
    private var window: NSWindow?
    private let settings: AppSettings
    private let store: ClipboardStore
    private let onClearAll: () -> Void

    init(settings: AppSettings, store: ClipboardStore, onClearAll: @escaping () -> Void) {
        self.settings = settings
        self.store = store
        self.onClearAll = onClearAll
    }

    func show() {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let contentView = PreferencesView(
            settings: settings,
            store: store,
            onClearAll: onClearAll
        )
        let hosting = NSHostingController(rootView: contentView)

        let window = NSWindow(contentViewController: hosting)
        window.title = "\(AppConfig.appName) 偏好设置"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 480, height: 420))
        window.center()
        window.makeKeyAndOrderFront(nil)

        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}

private struct PreferencesView: View {
    @ObservedObject var settings: AppSettings
    let store: ClipboardStore
    let onClearAll: () -> Void

    @State private var launchAtLogin: Bool = LaunchAtLoginService.isEnabled
    @State private var accessibilityGranted: Bool = PasteService.isAccessibilityTrusted()
    @State private var itemCount: Int = 0

    var body: some View {
        Form {
            Section("通用") {
                Toggle("登录 macOS 时自动启动", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { enabled in
                        let ok = LaunchAtLoginService.setEnabled(enabled)
                        if !ok {
                            launchAtLogin = LaunchAtLoginService.isEnabled
                        }
                    }

                Picker("全局呼出快捷键", selection: $settings.hotKey) {
                    ForEach(HotKeyConfig.presets, id: \.config) { preset in
                        Text(preset.label).tag(preset.config)
                    }
                }
                .pickerStyle(.menu)

                Text("默认快捷键为 ⌘ ⇧ N，无需系统辅助功能权限即可在任意应用上方呼出。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("交互与隐私") {
                Toggle("自动跳过密码管理器（1Password / 钥匙串 / Bitwarden）", isOn: $settings.ignorePasswordManagers)

                Toggle("点击卡片后自动粘贴到当前输入框", isOn: $settings.autoPasteEnabled)
                    .onChange(of: settings.autoPasteEnabled) { enabled in
                        if enabled && !PasteService.isAccessibilityTrusted() {
                            PasteService.requestAccessibilityPermission()
                        }
                        accessibilityGranted = PasteService.isAccessibilityTrusted()
                    }

                if settings.autoPasteEnabled {
                    HStack {
                        Label(
                            accessibilityGranted ? "已获得辅助功能权限" : "需要辅助功能权限以自动发送 ⌘V",
                            systemImage: accessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(accessibilityGranted ? .green : .orange)

                        Spacer()

                        if !accessibilityGranted {
                            Button("前往授权") {
                                PasteService.requestAccessibilityPermission()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                    accessibilityGranted = PasteService.isAccessibilityTrusted()
                                }
                            }
                            .controlSize(.small)
                        }
                    }
                }
            }

            Section("存储与数据") {
                HStack {
                    Text("已记录条目")
                    Spacer()
                    Text("\(itemCount) / \(AppConfig.maxHistoryCount) 条")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                HStack(spacing: 10) {
                    Button("在访达中打开数据目录") {
                        NSWorkspace.shared.open(store.storageDirectory)
                    }

                    Spacer()

                    Button("清空全部历史", role: .destructive) {
                        onClearAll()
                        refreshStatus()
                    }
                    .disabled(itemCount == 0)
                }
            }

            Section("关于") {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(AppConfig.appName) v\(AppConfig.appVersion)")
                            .font(.headline)
                        Text("开源免费 · 零网络权限 · 原生适配 Apple Silicon & Intel")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("MIT License")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 6)
        .frame(width: 480, height: 420)
        .onAppear {
            refreshStatus()
        }
    }

    private func refreshStatus() {
        itemCount = (try? store.totalCount()) ?? 0
        accessibilityGranted = PasteService.isAccessibilityTrusted()
        launchAtLogin = LaunchAtLoginService.isEnabled
    }
}
