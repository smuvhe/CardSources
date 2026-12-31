import SwiftUI

struct AddOnSettingsView: View {
    @ObservedObject var store: SourceStore
    @State private var showCleared = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Color.accentColor)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("卡片源", "Card Sources")).font(.headline)
                        Text("CardSources.dylib · 1.0.0")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            } header: {
                Text(L10n.t("关于", "About"))
            } footer: {
                Text(L10n.t(
                    "替换 LiveContainer 的「源」标签页：卡片式源列表、源内应用卡片、全部应用聚合、全局搜索、应用详情与版本历史。",
                    "Replaces LiveContainer's Sources tab with card-style sources, app cards, an aggregated app list, global search, and app details with version history."
                ))
            }

            Section {
                HStack {
                    Text(L10n.t("已添加的源", "Sources"))
                    Spacer()
                    Text("\(store.sources.count)").foregroundStyle(.secondary)
                }
                HStack {
                    Text(L10n.t("已加载的应用", "Loaded apps"))
                    Spacer()
                    Text("\(store.allApps.count)").foregroundStyle(.secondary)
                }
                Button {
                    Task { @MainActor in
                        await store.refreshAllSources()
                    }
                } label: {
                    HStack {
                        Text(L10n.t("刷新全部源", "Refresh All Sources"))
                        Spacer()
                        if store.isRefreshingAll {
                            ProgressView()
                        }
                    }
                }
                .disabled(store.sources.isEmpty || store.isRefreshingAll)

                Button(role: .destructive) {
                    store.clearCache()
                    showCleared = true
                } label: {
                    Text(L10n.t("清除源缓存", "Clear Source Cache"))
                }
            } header: {
                Text(L10n.t("操作", "Actions"))
            }

            Section {
                Text(L10n.t(
                    "1. 在「设置 → 附加组件」中关闭内置的「源」模块，避免它覆盖本模块的 URL Scheme 处理。",
                    "1. Turn off the built-in “Sources” add-on in Settings → Add-ons so it doesn't override this add-on's URL handler."
                ))
                Text(L10n.t(
                    "2. 本模块与内置源管理器共用存储位置和缓存，已有源会自动出现。",
                    "2. Sources and cache share the built-in manager's storage, so existing sources appear automatically."
                ))
                Text(L10n.t(
                    "3. 支持 livecontainer://source?url=源地址 直接添加源。",
                    "3. Deep links work: livecontainer://source?url=<source URL>."
                ))
            } header: {
                Text(L10n.t("使用提示", "Tips"))
            }
        }
        .navigationTitle(L10n.t("卡片源", "Card Sources"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(L10n.t("已清除缓存", "Cache Cleared"), isPresented: $showCleared) {
            Button(L10n.t("好", "OK"), role: .cancel) {}
        } message: {
            Text(L10n.t(
                "源缓存已清除，下次刷新时会重新下载源数据。",
                "The source cache was cleared. Source data will be downloaded again on the next refresh."
            ))
        }
    }
}
