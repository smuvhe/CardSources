import SwiftUI

struct AppDetailSheet: View {
    let app: SourceApp
    let sourceTint: Color?
    let onInstall: (SourceApp, SourceVersion?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerCard
                    installButton
                    if let details = app.details?.nilIfEmpty {
                        descriptionCard(details)
                    }
                    if !app.screenshots.isEmpty {
                        screenshotsSection
                    }
                    versionsSection
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(app.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("关闭", "Close")) {
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                IconView(url: app.iconURL, size: 82, cornerRadius: 19)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(app.name)
                            .font(.title3.bold())
                            .lineLimit(2)
                        if app.isBeta {
                            Text(L10n.t("测试版", "BETA").uppercased())
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.orange))
                        }
                    }
                    if let developer = app.developerName?.nilIfEmpty {
                        Text(developer)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let subtitle = app.subtitle?.nilIfEmpty {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let latest = app.latestVersion {
                        HStack(spacing: 6) {
                            metaChip(icon: "tag.fill", text: "v\(latest.versionLabel)")
                            if let size = latest.sizeLabel {
                                metaChip(icon: "internaldrive", text: size)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 5) {
                Image(systemName: "number")
                Text(app.bundleIdentifier)
                    .textSelection(.enabled)
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .lineLimit(1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: 22)
    }

    private func metaChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Color.accentColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.accentColor.opacity(0.14)))
        .lineLimit(1)
    }

    // MARK: - Install

    @ViewBuilder
    private var installButton: some View {
        if let latest = app.latestVersion {
            Button {
                onInstall(app, latest)
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.app.fill")
                    Text(L10n.t("安装 v\(latest.versionLabel)", "Install v\(latest.versionLabel)"))
                }
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            Text(L10n.t("这个应用没有可下载的版本", "This app has no downloadable version"))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Description

    private func descriptionCard(_ details: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("应用介绍", "About"))
                .font(.headline)
            Text(details)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: 18)
    }

    // MARK: - Screenshots

    private var screenshotsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("截图", "Screenshots"))
                .font(.headline)
                .padding(.horizontal, 2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(app.screenshots.enumerated()), id: \.offset) { entry in
                        AsyncImage(url: entry.element) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            case .failure:
                                screenshotPlaceholder
                            case .empty:
                                screenshotPlaceholder
                            @unknown default:
                                screenshotPlaceholder
                            }
                        }
                        .frame(width: 190, height: 340)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                        )
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var screenshotPlaceholder: some View {
        ZStack {
            Color(uiColor: .tertiarySystemFill)
            Image(systemName: "photo")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Version history

    private var versionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("版本历史", "Version History"))
                    .font(.headline)
                Spacer()
                if !app.versions.isEmpty {
                    Text(L10n.t("\(app.versions.count) 个版本", "\(app.versions.count) versions"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 2)

            if app.versions.isEmpty {
                Text(L10n.t("这个源没有提供版本列表。", "This source doesn't provide a version list."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .cardBackground(cornerRadius: 16)
            } else {
                ForEach(app.versions) { version in
                    VersionRow(version: version, isLatest: version.id == app.latestVersion?.id) {
                        onInstall(app, version)
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct VersionRow: View {
    let version: SourceVersion
    let isLatest: Bool
    let onInstall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Text("v\(version.versionLabel)")
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                if isLatest {
                    Text(L10n.t("最新", "Latest").uppercased())
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.accentColor))
                }
                Spacer(minLength: 4)
                Button(action: onInstall) {
                    Text(L10n.t("安装", "GET"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(Capsule().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
                .fixedSize()
            }

            HStack(spacing: 10) {
                if let date = version.dateLabel {
                    Label(date, systemImage: "calendar")
                }
                if let size = version.sizeLabel {
                    Label(size, systemImage: "internaldrive")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let note = version.localizedDescription?.nilIfEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: 16)
    }
}
