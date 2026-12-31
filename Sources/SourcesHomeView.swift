import SwiftUI
import Combine

enum SourcesRoute: Hashable {
    case allApps
    case source(URL)
}

struct SourcesHomeView: View {
    @ObservedObject var store: SourceStore
    @ObservedObject var handler: CardSourcesURLHandler
    @State private var searchText = ""
    @State private var showAddSheet = false
    @State private var pendingRemoval: SourceStore.SourceItem?
    @State private var selectedApp: AppSelection?
    @State private var errorMessage: String?

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool { !trimmedQuery.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    if isSearching {
                        searchResults
                    } else {
                        homeContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(L10n.t("源", "Sources"))
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text(L10n.t("搜索全部应用", "Search all apps"))
            )
            .toolbar { toolbarContent }
            .navigationDestination(for: SourcesRoute.self) { route in
                switch route {
                case .allApps:
                    AllAppsView(store: store)
                case .source(let url):
                    SourceDetailView(store: store, url: url)
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddSourceSheet(store: store)
            }
            .sheet(item: $selectedApp) { selection in
                AppDetailSheet(app: selection.app, sourceTint: selection.sourceTint) { app, version in
                    _ = store.install(app, version: version)
                }
            }
            .alert(
                L10n.t("移除源？", "Remove Source?"),
                isPresented: Binding(
                    get: { pendingRemoval != nil },
                    set: { if !$0 { pendingRemoval = nil } }
                )
            ) {
                Button(L10n.t("移除", "Remove"), role: .destructive) {
                    if let item = pendingRemoval {
                        store.removeSource(item)
                    }
                    pendingRemoval = nil
                }
                Button(L10n.t("取消", "Cancel"), role: .cancel) {
                    pendingRemoval = nil
                }
            } message: {
                if let item = pendingRemoval {
                    Text(L10n.t(
                        "将移除“\(item.displayName)”及其缓存，不会影响已安装的应用。",
                        "This removes “\(item.displayName)” and its cache. Installed apps are not affected."
                    ))
                }
            }
            .alert(
                L10n.t("出错了", "Something went wrong"),
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button(L10n.t("好", "OK"), role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task {
                store.loadIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("LCUITabSelectionDidChangeNotification"))) { _ in
                activateIfNeeded()
            }
            .onChange(of: handler.pendingURL) { _ in
                activateIfNeeded()
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if store.isRefreshingAll {
                ProgressView()
            } else {
                Button {
                    Task { @MainActor in
                        await store.refreshAllSources()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(store.sources.isEmpty)
                .accessibilityLabel(L10n.t("刷新全部", "Refresh All"))
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                showAddSheet = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel(L10n.t("添加源", "Add Source"))
        }
    }

    // MARK: - Home

    @ViewBuilder
    private var homeContent: some View {
        if store.sources.isEmpty {
            if store.isRefreshingAll {
                ProgressView()
                    .padding(.top, 90)
            } else {
                EmptyStateView(
                    systemImage: "books.vertical",
                    title: L10n.t("还没有添加源", "No sources yet"),
                    message: L10n.t(
                        "添加一个 AltStore / SideStore 源地址（JSON），这里会以卡片形式展示源和其中的应用。",
                        "Add an AltStore / SideStore source JSON URL. Sources and their apps will show up here as cards."
                    ),
                    actionTitle: L10n.t("添加源", "Add Source"),
                    action: { showAddSheet = true }
                )
            }
        } else {
            NavigationLink(value: SourcesRoute.allApps) {
                allAppsCard
            }
            .buttonStyle(PressableCardButtonStyle())

            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("我的源", "My Sources"))
                    .font(.title3.bold())
                Spacer()
                Text(L10n.t("\(store.sources.count) 个源", "\(store.sources.count) sources"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 6)
            .padding(.horizontal, 2)

            ForEach(store.sources) { item in
                NavigationLink(value: SourcesRoute.source(item.url)) {
                    SourceCardView(item: item)
                }
                .buttonStyle(PressableCardButtonStyle())
                .contextMenu {
                    Button {
                        Task { await store.refreshSource(item) }
                    } label: {
                        Label(L10n.t("刷新", "Refresh"), systemImage: "arrow.clockwise")
                    }
                    Button(role: .destructive) {
                        pendingRemoval = item
                    } label: {
                        Label(L10n.t("移除源", "Remove Source"), systemImage: "trash")
                    }
                }
            }
        }
    }

    private var allAppsCard: some View {
        let apps = store.allApps
        let activeSources = store.sources.filter { $0.feed != nil }.count
        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 54, height: 54)
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t("全部应用", "All Apps"))
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
                Text(L10n.t(
                    "来自 \(activeSources) 个源 · 共 \(apps.count) 个应用",
                    "\(apps.count) apps from \(activeSources) sources"
                ))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
            }
            Spacer(minLength: 4)
            Image(systemName: "arrow.right.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color.accentColor, Color.accentColor.opacity(0.72)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: - Global search

    @ViewBuilder
    private var searchResults: some View {
        let query = trimmedQuery
        let items = store.allApps.filter { item in
            item.app.name.matchesSearch(query)
                || item.app.bundleIdentifier.matchesSearch(query)
                || (item.app.developerName ?? "").matchesSearch(query)
                || (item.app.subtitle ?? "").matchesSearch(query)
                || item.sourceName.matchesSearch(query)
        }.sorted {
            ($0.app.latestDate ?? .distantPast) > ($1.app.latestDate ?? .distantPast)
        }

        if items.isEmpty {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: L10n.t("没有找到相关应用", "No apps found"),
                message: L10n.t("换个关键词试试", "Try a different keyword")
            )
        } else {
            HStack {
                Text(L10n.t("找到 \(items.count) 个应用", "\(items.count) results"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 2)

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

    // MARK: - Deep link

    private func activateIfNeeded() {
        guard let helper = NSClassFromString("LCUITweakHelper") as? LCUITabSelection.Type,
              helper.selectedTab == "sources" else { return }
        store.loadIfNeeded()
        guard let url = handler.pendingURL else { return }
        handler.pendingURL = nil
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if let value = components?.queryItems?.first(where: { $0.name == "url" })?.value?.nilIfEmpty {
            Task { @MainActor in
                if let error = await store.addSource(from: value) {
                    errorMessage = error
                }
            }
        }
    }
}
