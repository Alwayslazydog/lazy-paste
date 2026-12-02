import SwiftUI
import LazyPasteCore

struct HistoryPanelView: View {
    @ObservedObject var viewModel: HistoryPanelViewModel
    @ObservedObject var settings: AppSettings
    @Namespace private var filterNamespace
    @FocusState private var isSearchFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    private let columns = [
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 14),
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 14),
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 14)
    ]

    var body: some View {
        ZStack {
            // Native macOS frosted glass background with balanced legibility tint
            VisualEffectView(
                material: .hudWindow,
                blendingMode: .behindWindow,
                state: .active
            )

            if colorScheme == .dark {
                Color.black.opacity(0.28)
                    .allowsHitTesting(false)
            }

            // Subtle Apple-style glass top sheen
            LinearGradient(
                colors: [
                    Color.white.opacity(colorScheme == .dark ? 0.08 : 0.34),
                    Color.white.opacity(colorScheme == .dark ? 0.01 : 0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                Divider()
                    .opacity(colorScheme == .dark ? 0.18 : 0.25)

                contentArea

                Divider()
                    .opacity(colorScheme == .dark ? 0.16 : 0.22)

                footerBar
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
            }

            if let toast = viewModel.toastMessage {
                VStack {
                    CopyToastView(message: toast)
                        .padding(.top, 18)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.28 : 0.72),
                            Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
                .allowsHitTesting(false)
        )
        .scaleEffect(viewModel.isPresented ? 1.0 : 0.96)
        .offset(y: viewModel.isPresented ? 0 : -8)
        .opacity(viewModel.isPresented ? 1.0 : 0.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.86), value: viewModel.isPresented)
        .onChange(of: viewModel.isPresented) { presented in
            if presented {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    isSearchFocused = true
                }
            } else {
                isSearchFocused = false
            }
        }
    }

    private var headerBar: some View {
        VStack(spacing: 11) {
            HStack(spacing: 10) {
                // Search capsule
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField("搜索历史文本、代码或来源应用…", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .focused($isSearchFocused)

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(settings.hotKey.displayString)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            isSearchFocused ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.07),
                            lineWidth: isSearchFocused ? 1.2 : 0.6
                        )
                )

                // Clear all quick button
                Button {
                    viewModel.onRequestClearAll?()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(viewModel.totalCount > 0 ? .secondary : .quaternary)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.045))
                        )
                }
                .buttonStyle(.plain)
                .disabled(viewModel.totalCount == 0)
                .help("清空全部历史")
            }

            HStack(spacing: 8) {
                // Segmented glass filter pills
                HStack(spacing: 4) {
                    ForEach(ClipboardFilter.allCases) { filter in
                        let active = viewModel.selectedFilter == filter
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.84)) {
                                viewModel.selectedFilter = filter
                            }
                        } label: {
                            Text(filter.title)
                                .font(.system(size: 12, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? .primary : .secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background {
                                    if active {
                                        Capsule(style: .continuous)
                                            .fill(colorScheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.85))
                                            .shadow(color: .black.opacity(colorScheme == .dark ? 0.2 : 0.08), radius: 3, y: 1)
                                            .matchedGeometryEffect(id: "ActiveFilterPill", in: filterNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    Capsule(style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05))
                )

                Spacer()

                if settings.isMonitoringPaused {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                        Text("已暂停记录")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.12), in: Capsule(style: .continuous))
                }

                Text("\(viewModel.totalCount) / \(AppConfig.maxHistoryCount)")
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.055), in: Capsule(style: .continuous))
            }
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        if viewModel.items.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: viewModel.searchQuery.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(.tertiary)

                Text(viewModel.searchQuery.isEmpty ? "剪贴板历史为空" : "未找到匹配的内容")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text(viewModel.searchQuery.isEmpty
                     ? "复制任意文字、截图或图文，LazyPaste 会安静地为你保存最近 1608 条记录"
                     : "试试更换关键词，或切换到「全部」分类查看")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(32)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                            ClipboardCardView(
                                item: item,
                                mediaStore: viewModel.store.mediaStore,
                                isSelected: index == viewModel.selectedIndex,
                                onCopy: {
                                    viewModel.selectedIndex = index
                                    viewModel.copyItem(item)
                                },
                                onDelete: {
                                    viewModel.deleteItem(item)
                                }
                            )
                            .id(item.id)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 16)
                }
                .onChange(of: viewModel.selectedIndex) { newIndex in
                    if viewModel.items.indices.contains(newIndex) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            proxy.scrollTo(viewModel.items[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.accentColor)
                Text("LazyPaste")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            shortcutHint("点击 / ↵", label: "重新复制")
            shortcutHint("↑↓←→", label: "导航")
            shortcutHint("⌘⌫", label: "删除")
            shortcutHint("ESC", label: "关闭")
        }
    }

    private func shortcutHint(_ key: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
        }
    }
}
