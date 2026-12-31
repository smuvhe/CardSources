import SwiftUI
import UIKit

// MARK: - Shared

struct PressableCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct CardBackground: ViewModifier {
    var cornerRadius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
    }
}

extension View {
    func cardBackground(cornerRadius: CGFloat = 20) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius))
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 46, weight: .regular))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .clipShape(Capsule())
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 44)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Remote icon

struct IconView: View {
    let url: URL?
    var size: CGFloat = 52
    var cornerRadius: CGFloat = 13

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        placeholder
                    case .empty:
                        placeholder
                    @unknown default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [Color.accentColor.opacity(0.45), Color.accentColor.opacity(0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "app.dashed")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
        }
    }
}

// MARK: - App banner card (the classic LiveContainer card, with version info)

struct AppBannerCard: View {
    let app: SourceApp
    let fallbackTint: Color?
    let onOpen: () -> Void
    let onInstall: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var tint: Color? { app.tintColor ?? fallbackTint }

    private var textColor: Color {
        _ = colorScheme
        return tint?.readableTextColor() ?? Color.primary
    }

    private var subColor: Color {
        _ = colorScheme
        return tint?.readableTextColor().opacity(0.78) ?? Color.secondary
    }

    private var backgroundColor: Color {
        _ = colorScheme
        return tint.map { $0.opacity(0.45) } ?? Color(uiColor: .secondarySystemGroupedBackground)
    }

    var body: some View {
        HStack(spacing: 12) {
            IconView(url: app.iconURL, size: 58, cornerRadius: 13)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(textColor)
                        .lineLimit(1)
                    if app.isBeta {
                        Text(L10n.t("测试版", "BETA").uppercased())
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.orange))
                    }
                }
                Text(app.versionLine)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(subColor)
                    .lineLimit(1)
                if let subline = app.subline {
                    Text(subline)
                        .font(.system(size: 11))
                        .foregroundColor(subColor)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Button(action: onInstall) {
                Text(L10n.t("安装", "GET"))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Capsule().fill(tint ?? Color.accentColor))
            }
            .buttonStyle(.plain)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(minHeight: 84)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(backgroundColor)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture(perform: onOpen)
    }
}

// MARK: - Source card

struct SourceCardView: View {
    let item: SourceStore.SourceItem

    var body: some View {
        HStack(spacing: 14) {
            IconView(url: item.primaryIconURL, size: 52, cornerRadius: 13)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.displayName)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                    if item.isLoading {
                        ProgressView().scaleEffect(0.7)
                    }
                }
                if let subtitle = item.feed?.subtitle?.nilIfEmpty {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if let host = item.url.host {
                    Text(host)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let feed = item.feed {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2")
                        Text(L10n.t("\(feed.apps.count) 个应用", "\(feed.apps.count) apps"))
                        if let updated = SourceFormat.relativeString(for: item.latestAppDate) {
                            Text("·")
                            Text(L10n.t("最近更新 \(updated)", "updated \(updated)"))
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                if let error = item.error {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(error).lineLimit(1)
                    }
                    .font(.caption2)
                    .foregroundStyle(.orange)
                } else if item.feed == nil && item.isLoading {
                    Text(L10n.t("正在加载…", "Loading…"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }
}
