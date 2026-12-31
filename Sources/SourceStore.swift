import Foundation
import Combine
import CryptoKit

/// Mirrors the host's Swift protocol (resolved at runtime via NSClassFromString).
@objc protocol LCUITabSelection: NSObjectProtocol {
    static var selectedTab: String { get }
    static func selectTab(_ tag: String) -> Bool
}

@MainActor
final class SourceStore: ObservableObject {
    struct SourceItem: Identifiable, Hashable {
        let url: URL
        var feed: SourceFeed?
        var isLoading: Bool = false
        var error: String?
        var lastUpdated: Date?

        var id: URL { url }

        var displayName: String {
            if let feed = feed, !feed.name.isEmpty { return feed.name }
            if let host = url.host, !host.isEmpty { return host }
            return url.absoluteString
        }

        var primaryIconURL: URL? {
            if let icon = feed?.iconURL { return icon }
            return feed?.apps.first(where: { $0.iconURL != nil })?.iconURL
        }

        var appCount: Int { feed?.apps.count ?? 0 }

        var latestAppDate: Date? {
            feed?.apps.compactMap { $0.latestDate }.max()
        }
    }

    static let shared = SourceStore()

    @Published private(set) var sources: [SourceItem] = []
    @Published private(set) var isRefreshingAll = false

    private let defaultsKey = "LCAltStoreSourceURLs"
    private let cacheDirectoryName = "AltStoreSourceCache"
    private var hasLoaded = false
    private var defaultsObserver: NSObjectProtocol?

    // MARK: - Loading

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        loadStoredSources()
        // The built-in Sources page (and 3.8.0 deep links) writes the same
        // defaults key. Keep our list in sync when that happens.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncStoredSourcesIfNeeded()
            }
        }
        Task { [weak self] in
            await self?.refreshAllSources()
        }
    }

    private func syncStoredSourcesIfNeeded() {
        let stored = (UserDefaults.standard.array(forKey: defaultsKey) as? [String] ?? [])
            .compactMap { URL(string: $0) }
        guard stored != sources.map(\.url) else { return }
        var updated: [SourceItem] = []
        for url in stored {
            if let existing = sources.first(where: { $0.url == url }) {
                updated.append(existing)
            } else {
                var item = SourceItem(url: url, isLoading: true)
                if let data = cachedData(for: url),
                   let feed = try? SourceLoader.decode(from: data, baseURL: url) {
                    item.feed = feed
                    item.isLoading = false
                }
                updated.append(item)
            }
        }
        sources = updated
        Task { [weak self] in
            guard let self else { return }
            for item in self.sources where item.feed == nil && !item.isLoading {
                await self.refreshSource(item)
            }
        }
    }

    /// Call after the user pulls to refresh or taps "refresh all".
    func refreshAllSources() async {
        guard !isRefreshingAll else { return }
        let urls = sources.map { $0.url }
        guard !urls.isEmpty else { return }
        isRefreshingAll = true
        defer { isRefreshingAll = false }
        for url in urls {
            await refreshSource(url: url)
        }
    }

    func refreshSource(_ item: SourceItem) async {
        await refreshSource(url: item.url)
    }

    private func refreshSource(url: URL) async {
        guard let index = sources.firstIndex(where: { $0.url == url }) else { return }
        sources[index].isLoading = true
        sources[index].error = nil
        let previousData = cachedData(for: url)
        do {
            let (feed, data) = try await SourceLoader.load(from: url)
            guard let idx = sources.firstIndex(where: { $0.url == url }) else { return }
            sources[idx].isLoading = false
            sources[idx].lastUpdated = Date()
            if let previousData, previousData == data {
                if sources[idx].feed == nil { sources[idx].feed = feed }
                return
            }
            sources[idx].feed = feed
            storeCache(data, for: url)
        } catch {
            guard let idx = sources.firstIndex(where: { $0.url == url }) else { return }
            sources[idx].isLoading = false
            sources[idx].error = error.localizedDescription
        }
    }

    // MARK: - Mutations

    /// Returns an error message for invalid/duplicate input, otherwise nil.
    /// A source that was added but failed to download stays in the list with
    /// `error` set, exactly like the built-in manager.
    func addSource(from rawValue: String) async -> String? {
        guard let normalizedURL = normalizeSourceURL(from: rawValue) else {
            return L10n.t("源地址无效", "Invalid source URL")
        }
        if sources.contains(where: { $0.url == normalizedURL }) {
            return L10n.t("这个源已经添加过了", "This source has already been added")
        }
        sources.append(SourceItem(url: normalizedURL, isLoading: true))
        persistSources()
        await refreshSource(url: normalizedURL)
        return nil
    }

    func removeSource(_ item: SourceItem) {
        sources.removeAll { $0.url == item.url }
        persistSources()
        removeCache(for: item.url)
    }

    func item(for url: URL) -> SourceItem? {
        sources.first(where: { $0.url == url })
    }

    var allApps: [SourcedApp] {
        sources.flatMap { item -> [SourcedApp] in
            guard let feed = item.feed else { return [] }
            return feed.apps.map {
                SourcedApp(app: $0, sourceURL: item.url, sourceName: feed.name, sourceTint: feed.tintColor)
            }
        }
    }

    // MARK: - Install (reuses LiveContainer's own flow)

    @discardableResult
    func install(_ app: SourceApp, version: SourceVersion? = nil) -> Bool {
        guard let downloadURL = version?.downloadURL ?? app.primaryDownloadURL else { return false }
        if let helper = NSClassFromString("LCUITweakHelper") as? LCUITabSelection.Type {
            // Nightly AddOns mode.
            _ = helper.selectTab("apps")
        } else {
            // LiveContainer 3.8.0 host-tweak mode.
            _ = CardSourcesOverlay.selectAppsTab()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            NotificationCenter.default.post(
                name: Notification.Name("InstallAppNotification"),
                object: ["url": downloadURL]
            )
        }
        return true
    }

    func clearCache() {
        guard let directory = cacheDirectory() else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Persistence

    private func loadStoredSources() {
        let stored = UserDefaults.standard.array(forKey: defaultsKey) as? [String] ?? []
        let urls = stored.compactMap { URL(string: $0) }
        sources = urls.map { SourceItem(url: $0, isLoading: false) }
        for index in sources.indices {
            let url = sources[index].url
            if let data = cachedData(for: url),
               let cachedFeed = try? SourceLoader.decode(from: data, baseURL: url) {
                sources[index].feed = cachedFeed
            }
        }
    }

    private func persistSources() {
        UserDefaults.standard.set(sources.map { $0.url.absoluteString }, forKey: defaultsKey)
    }

    private func normalizeSourceURL(from rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("/") {
            return URL(fileURLWithPath: trimmed)
        }
        if let url = URL(string: trimmed), let scheme = url.scheme, !scheme.isEmpty {
            return url
        }
        return URL(string: "https://\(trimmed)")
    }
}

// MARK: - Cache (same folder/format as the built-in add-on)

private extension SourceStore {
    func cacheDirectory() -> URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let directory = caches.appendingPathComponent(cacheDirectoryName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    func cacheFileURL(for url: URL) -> URL? {
        guard let directory = cacheDirectory() else { return nil }
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent("\(hex).json")
    }

    func cachedData(for url: URL) -> Data? {
        guard let fileURL = cacheFileURL(for: url) else { return nil }
        return try? Data(contentsOf: fileURL)
    }

    func storeCache(_ data: Data, for url: URL) {
        guard let fileURL = cacheFileURL(for: url) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func removeCache(for url: URL) {
        guard let fileURL = cacheFileURL(for: url) else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }
}
