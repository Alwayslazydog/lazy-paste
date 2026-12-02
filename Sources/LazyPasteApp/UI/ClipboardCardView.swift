import SwiftUI
import AppKit
import LazyPasteCore

struct ClipboardCardView: View {
    let item: ClipboardItem
    let mediaStore: MediaStore
    let isSelected: Bool
    let onCopy: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false
    @State private var isPressed = false
    @State private var thumbnail: NSImage?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .topTrailing) {
            cardContent
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 164, maxHeight: 164, alignment: .topLeading)
                .background(cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(cardBorder)
                .shadow(
                    color: Color.black.opacity(shadowOpacity),
                    radius: isHovered ? 12 : 5,
                    x: 0,
                    y: isHovered ? 6 : 2
                )
                .scaleEffect(isPressed ? 0.972 : (isHovered ? 1.016 : 1.0))
                .animation(.spring(response: 0.24, dampingFraction: 0.78), value: isHovered)
                .animation(.spring(response: 0.16, dampingFraction: 0.7), value: isPressed)

            if isHovered {
                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)
                .padding(8)
                .transition(.opacity.combined(with: .scale(scale: 0.85)))
                .help("删除此条记录")
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            isPressed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
                isPressed = false
                onCopy()
            }
        }
        .task(id: item.thumbPath ?? item.imagePath) {
            await loadThumbnailIfNeeded()
        }
    }

    @ViewBuilder
    private var cardContent: some View {
        switch item.kind {
        case .image:
            imageCardBody
        case .rich:
            richCardBody
        case .text:
            textCardBody
        }
    }

    private var textCardBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            cardHeader

            Text(item.previewText)
                .font(looksLikeCode(item.previewText)
                      ? .system(size: 11.5, weight: .regular, design: .monospaced)
                      : .system(size: 12.5, weight: .regular, design: .default))
                .foregroundStyle(.primary.opacity(0.92))
                .lineSpacing(3)
                .lineLimit(5)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack(spacing: 6) {
                Text(item.metadataSummary)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)

                Spacer()

                if isHovered || isSelected {
                    Label("点击复制", systemImage: "doc.on.doc")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                        .transition(.opacity)
                }
            }
        }
        .padding(13)
    }

    private var imageCardBody: some View {
        ZStack {
            // Color.clear strictly locks the card to the grid column width & height so
            // wide/tall images with scaledToFill never expand or bleed across neighbors.
            Color.clear
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .overlay {
                    if let thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle()
                            .fill(Color.primary.opacity(0.05))
                            .overlay(
                                Image(systemName: "photo")
                                    .font(.system(size: 24, weight: .light))
                                    .foregroundStyle(.tertiary)
                            )
                    }
                }
                .clipped()

            // Soft top & bottom scrim for legibility
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.36), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 44)

                Spacer()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.48)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 46)
            }
            .allowsHitTesting(false)

            VStack {
                HStack(spacing: 5) {
                    floatingPill(
                        icon: "photo.fill",
                        text: item.sourceAppName ?? "图片"
                    )
                    Spacer()
                }
                Spacer()
                HStack(spacing: 6) {
                    Text(item.relativeTimeString())
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.55), radius: 2, y: 1)

                    Spacer()

                    if let dim = item.dimensionsLabel {
                        Text(dim)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.95))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.52), in: Capsule(style: .continuous))
                    }
                }
            }
            .padding(10)
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .clipped()
    }

    private var richCardBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Color.clear
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 82, maxHeight: 82)
                    .overlay {
                        if let thumbnail {
                            Image(nsImage: thumbnail)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Rectangle()
                                .fill(Color.accentColor.opacity(0.08))
                                .overlay(
                                    Image(systemName: "doc.richtext")
                                        .font(.system(size: 20, weight: .medium))
                                        .foregroundStyle(Color.accentColor.opacity(0.75))
                                )
                        }
                    }
                    .clipped()

                floatingPill(icon: "doc.richtext.fill", text: "图文")
                    .padding(8)
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 82, maxHeight: 82)
            .clipped()

            VStack(alignment: .leading, spacing: 4) {
                Text(item.previewText.isEmpty ? "图文混合内容" : item.previewText)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.primary.opacity(0.92))
                    .lineLimit(2)
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 0)

                HStack(spacing: 5) {
                    if let source = item.sourceAppName {
                        Text(source)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text("·")
                            .foregroundStyle(.tertiary)
                    }
                    Text(item.relativeTimeString())
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
    }

    private var cardHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: item.kind.symbolName)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color.accentColor.opacity(0.85))
                .frame(width: 18, height: 18)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))

            if let appName = item.sourceAppName, !appName.isEmpty {
                Text(appName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text(item.kind.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Text(item.relativeTimeString())
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(.tertiary)
                .padding(.trailing, isHovered ? 20 : 0)
        }
    }

    private func floatingPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .semibold))
            Text(text)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(Color.black.opacity(0.45), in: Capsule(style: .continuous))
    }

    private var cardBackground: some View {
        Group {
            if colorScheme == .dark {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.black.opacity(isHovered ? 0.34 : 0.24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Color.white.opacity(isHovered ? 0.11 : 0.06))
                    )
            } else {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(isHovered ? 0.88 : 0.72))
            }
        }
    }

    private var cardBorder: some View {
        let strokeColor: Color
        let lineWidth: CGFloat

        if isSelected {
            strokeColor = Color.accentColor.opacity(0.92)
            lineWidth = 2.0
        } else if isHovered {
            strokeColor = colorScheme == .dark
                ? Color.white.opacity(0.32)
                : Color.black.opacity(0.16)
            lineWidth = 1.0
        } else {
            strokeColor = colorScheme == .dark
                ? Color.white.opacity(0.12)
                : Color.black.opacity(0.08)
            lineWidth = 0.75
        }

        return RoundedRectangle(cornerRadius: 15, style: .continuous)
            .strokeBorder(strokeColor, lineWidth: lineWidth)
    }

    private var shadowOpacity: Double {
        if colorScheme == .dark {
            return isHovered ? 0.36 : 0.18
        }
        return isHovered ? 0.12 : 0.05
    }

    private func looksLikeCode(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") { return false }
        let signals = ["func ", "const ", "import ", "class ", "struct ", "=>", "{", "};", "SELECT ", "git "]
        return signals.contains(where: { trimmed.contains($0) })
    }

    private struct SendableImageBox: @unchecked Sendable {
        let image: NSImage?
    }

    private func loadThumbnailIfNeeded() async {
        guard let relPath = item.thumbPath ?? item.imagePath else {
            thumbnail = nil
            return
        }
        let storeRef = mediaStore
        let box = await Task.detached(priority: .userInitiated) {
            SendableImageBox(image: storeRef.loadThumbnailImage(relativePath: relPath))
        }.value
        await MainActor.run {
            self.thumbnail = box.image
        }
    }
}
