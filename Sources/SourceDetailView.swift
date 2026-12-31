import SwiftUI
import UIKit

struct SourceDetailView: View {
    @ObservedObject var store: SourceStore
    let url: URL

    @State private var selectedApp: AppSelection?
    @State private var showRemoveConfirm = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var item: SourceStore.SourceItem? {
        store.item(for: url)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if let item {
                    headerCard(item)
                    if let error = item.error {
                        errorCard(error, item: item)
                    }
                    appsSection(item)
                } else {
                    EmptyStateView(
                        systemImage: "questionmark.folder",
                        title: L10n.t("源已不存在", "Source not found"),
                        message: L10n.t("它可能已被移除。", "It may have been removed.")
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(item?.displayName ?? L10n.t("源", "Source"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $selectedApp) { selection in
            AppDetailSheet(app: selection.app, sourceTint: selection.sourceTint) { app, version in
                _ = store.install(app, version: version)
            }
        }
        .alert(L10n.t("移除源？", "Remove Source?"), isPresented: $showRemoveConfirm) {
            Button(L10n.t("移除", "Remove"), role: .destructive) {
                if let item {
                    store.removeSource(item)
                }
                dismiss()
            }
            Button(L10n.t("取消", "Cancel"), role: .cancel) {}
        } message: {
            if let item {
                Text(L10n.t(
                    "将移除“\(item.displayName)”及其缓存，不会影响已安装的应用。",
                    "This removes “\(item.displayName)” and its cache. Installed apps are not affected."
                ))
            }
        }
        .task {
            store.loadIfNeeded()
        }
    }

    // MARK: - Header

    private func headerCard(_ item: SourceStore.SourceItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                IconView(url: item.primaryIconURL, size: 64, cornerRadius: 16)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayName)
                        .font(.title2.bold())
                        .lineLimit(2)
                    if let subtitle = item.feed?.subtitle?.nilIfEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let website = item.feed?.website {
                        Button {
                            openURL(website)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "link")
                                Text(website.host ?? website.absoluteString).lineLimit(1)
                            }
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 0)
            }

            if let details = item.feed?.details?.nilIfEmpty {
                Text(details)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                statChip(icon: "square.grid.2x2", text: L10n.t("\(item.appCount) 个应用", "\(item.appCount) apps"))
                if let updated = SourceFormat.relativeString(for: item.latestAppDate) {
                    statChip(icon: "clock", text: L10n.t("最近更新 \(updated)", "updated \(updated)"))
                }
                if item.isLoading {
                    ProgressView().scaleEffect(0.7)
                }
                Spacer(minLength: 0)
            }

            Text(item.url.absoluteString)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(2)
                .textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: 24)
    }

    private func statChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color(uiColor: .tertiarySystemFill)))
    }

    private func errorCard(_ error: String, item: SourceStore.SourceItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.feed == nil
                     ? L10n.t("加载失败", "Failed to load")
                     : L10n.t("刷新失败，正在显示缓存内容", "Refresh failed, showing cached data"))
                    .font(.subheadline.weight(.semibold))
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await store.refreshSource(item) }
                } label: {
                    Text(L10n.t("重试", "Retry"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .cardBackground(cornerRadius: 18)
    }

    // MARK: - Apps

    @ViewBuilder
    private func appsSection(_ item: SourceStore.SourceItem) -> some View {
        if let feed = item.feed {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("全部应用", "Apps"))
                    .font(.headline)
                Spacer()
                Text(L10n.t("\(feed.apps.count) 个", "\(feed.apps.count)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 6)
            .padding(.horizontal, 2)

            if feed.apps.isEmpty {
                EmptyStateView(
                    systemImage: "shippingbox",
                    title: L10n.t("这个源里没有应用", "This source has no apps"),
                    message: L10n.t("源返回的应用列表为空。", "The source returned an empty app list.")
                )
            } else {
                ForEach(feed.apps) { app in
                    AppBannerCard(
                        app: app,
                        fallbackTint: feed.tintColor,
                        onOpen: {
                            selectedApp = AppSelection(app: app, sourceTint: feed.tintColor)
                        },
                        onInstall: {
                            _ = store.install(app)
                        }
                    )
                }
            }
        } else if item.isLoading {
            ProgressView(L10n.t("正在加载源…", "Loading source…"))
                .padding(.top, 50)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            if let item {
                HStack(spacing: 14) {
                    if item.isLoading {
                        ProgressView()
                    } else {
                        Button {
                            Task { await store.refreshSource(item) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityLabel(L10n.t("刷新", "Refresh"))
                    }
                    Menu {
                        Button {
                            UIPasteboard.general.string = item.url.absoluteString
                        } label: {
                            Label(L10n.t("复制源地址", "Copy Source URL"), systemImage: "doc.on.doc")
                        }
                        if let website = item.feed?.website {
                            Button {
                                openURL(website)
                            } label: {
                                Label(L10n.t("打开网站", "Open Website"), systemImage: "safari")
                            }
                        }
                        Button(role: .destructive) {
                            showRemoveConfirm = true
                        } label: {
                            Label(L10n.t("移除源", "Remove Source"), systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }
}
