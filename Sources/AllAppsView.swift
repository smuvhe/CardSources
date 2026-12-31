import SwiftUI
import Combine

enum AppSortOrder: String, CaseIterable, Identifiable {
    case recent
    case name
    case source

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return L10n.t("最近更新", "Recently Updated")
        case .name: return L10n.t("按名称", "Name")
        case .source: return L10n.t("按来源", "Source")
        }
    }

    var icon: String {
        switch self {
        case .recent: return "clock"
        case .name: return "textformat.abc"
        case .source: return "books.vertical"
        }
    }
}

struct AllAppsView: View {
    @ObservedObject var store: SourceStore
    @State private var query = ""
    @State private var selectedSource: URL?
    @State private var sort: AppSortOrder = .recent
    @State private var selectedApp: AppSelection?

    private var filteredApps: [SourcedApp] {
        var items = store.allApps
        if let selectedSource {
            items = items.filter { $0.sourceURL == selectedSource }
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            items = items.filter { item in
                item.app.name.matchesSearch(q)
                    || item.app.bundleIdentifier.matchesSearch(q)
                    || (item.app.developerName ?? "").matchesSearch(q)
                    || (item.app.subtitle ?? "").matchesSearch(q)
                    || item.sourceName.matchesSearch(q)
            }
        }
        switch sort {
        case .recent:
            items.sort { ($0.app.latestDate ?? .distantPast) > ($1.app.latestDate ?? .distantPast) }
        case .name:
            items.sort { $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending }
        case .source:
            items.sort { lhs, rhs in
                let result = lhs.sourceName.localizedCaseInsensitiveCompare(rhs.sourceName)
                if result == .orderedSame {
                    return lhs.app.name.localizedCaseInsensitiveCompare(rhs.app.name) == .orderedAscending
                }
                return result == .orderedAscending
            }
        }
        return items
    }

    var body: some View {
        VStack(spacing: 0) {
            chipsBar
            ScrollView {
                LazyVStack(spacing: 12) {
                    listContent
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .refreshable {
                await store.refreshAllSources()
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(L10n.t("全部应用", "All Apps"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text(L10n.t("搜索应用、开发者或 Bundle ID", "Search apps, developers or bundle IDs"))
        )
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Picker(L10n.t("排序", "Sort"), selection: $sort) {
                        ForEach(AppSortOrder.allCases) { order in
                            Label(order.title, systemImage: order.icon).tag(order)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down.circle")
                }
                .accessibilityLabel(L10n.t("排序", "Sort"))
            }
        }
        .sheet(item: $selectedApp) { selection in
            AppDetailSheet(app: selection.app, sourceTint: selection.sourceTint) { app, version in
                _ = store.install(app, version: version)
            }
        }
        .task {
            store.loadIfNeeded()
        }
        .onChange(of: store.sources) { newSources in
            if let selectedSource, !newSources.contains(where: { $0.url == selectedSource }) {
                self.selectedSource = nil
            }
        }
    }

    // MARK: - Source filter chips

    private var chipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: L10n.t("全部", "All"), count: store.allApps.count, selected: selectedSource == nil) {
                    selectedSource = nil
                }
                ForEach(store.sources) { item in
                    chip(title: item.displayName, count: item.appCount, selected: selectedSource == item.url) {
                        selectedSource = item.url
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private func chip(title: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text("\(count)")
                    .font(.system(size: 11, weight: .medium))
                    .opacity(0.7)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(
                Capsule().fill(selected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - List

    @ViewBuilder
    private var listContent: some View {
        let items = filteredApps
        let isSearching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if store.sources.isEmpty {
            if store.isRefreshingAll {
                ProgressView()
                    .padding(.top, 80)
            } else {
                EmptyStateView(
                    systemImage: "square.stack.3d.up",
                    title: L10n.t("还没有可显示的应用", "Nothing to show yet"),
                    message: L10n.t("请先在「源」页添加一个源。", "Add a source in the Sources tab first.")
                )
            }
        } else if items.isEmpty {
            if store.isRefreshingAll {
                ProgressView(L10n.t("正在加载源…", "Loading sources…"))
                    .padding(.top, 80)
            } else {
                EmptyStateView(
                    systemImage: isSearching || selectedSource != nil ? "magnifyingglass" : "shippingbox",
                    title: isSearching ? L10n.t("没有找到相关应用", "No apps found") : L10n.t("这里还没有应用", "No apps here yet"),
                    message: isSearching
                        ? L10n.t("换个关键词或切换到其他源试试。", "Try another keyword or pick a different source.")
                        : L10n.t("选择的源里没有可显示的应用。", "The selected sources have no apps to show.")
                )
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("共 \(items.count) 个应用", "\(items.count) apps"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Label(sort.title, systemImage: sort.icon)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Image(systemName: "books.vertical")
                        Text(item.sourceName)
                        Spacer()
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)

                    AppBannerCard(
                        app: item.app,
                        fallbackTint: item.sourceTint,
                        onOpen: {
                            selectedApp = AppSelection(app: item.app, sourceTint: item.sourceTint)
                        },
                        onInstall: {
                            _ = store.install(item.app)
                        }
                    )
                }
            }
        }
    }
}
