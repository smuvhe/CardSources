# CardSources —— LiveContainer「源」页面卡片重制版

一个 dylib 模块，用它替换 LiveContainer 的「源」标签页为：源卡片 → 源内应用卡片两级结构 + 全局搜索 + 聚合「全部应用」+ 应用详情/版本历史。

支持两种运行方式：

| LiveContainer 版本 | 加载方式 | 放置位置 |
|---|---|---|
| **稳定版 3.8.0** | 设置里开启「注入到 LiveContainer 自身」（`LCLoadTweaksToSelf`），由 TweakLoader 作为宿主 tweak 加载 | `Documents/Tweaks/CardSources.dylib`（Tweaks 根目录） |
| **nightly**（2026-12-27 及以后，含 UIAddOns） | 设置 → 附加组件（Add-ons）加载外部 UIAddOn | `Documents/Tweaks/UIAddOns/CardSources.dylib` |

> 3.8.0 没有 UIAddOns/`LCUITweakHelper`。本模块在 3.8.0 下改用与「LC 源列表」等宿主 tweak 相同的思路：通过 `LCLoadTweaksToSelf` 加载进 LiveContainer 进程，hook `UIViewController` 生命周期和 `UITabBarController` 切换，在选中「源」标签时把新版界面覆盖到源页上。

## 功能

- **源首页**：顶部「全部应用」聚合入口卡片；下面是源卡片（图标、名称、副标题、应用数、最近更新、加载/错误状态）。
- **源详情**：头部信息卡（图标、名称、简介、官网、应用数、地址）；源内应用用**卡片**展示（图标、名称、Beta 标记、`v版本 (build) · Bundle ID`、副标题/开发者、安装胶囊按钮）。
- **应用详情**：图标、开发者、版本/大小、Bundle ID、介绍、截图横滑、**版本历史**（每版单独安装）。
- **全部应用页**：跨源聚合、按源筛选、排序（最近更新 / 名称 / 来源）、页内搜索、下拉刷新。
- **全局搜索**：源首页搜索框直接跨源搜索应用名 / Bundle ID / 开发者 / 副标题 / 源名。
- **添加源**：`+` 打开添加页，支持 AltStore / SideStore 源 JSON；可删除、有错误提示。
- **安装**：复用 LiveContainer 自身流程（切到「应用」标签并发送 `InstallAppNotification`）。
- **数据兼容**：沿用 `LCAltStoreSourceURLs` 和缓存目录 `AltStoreSourceCache`，已有源和缓存自动保留；内置源页/深链新增源时列表会自动同步。
- **nightly 专属**：URL Scheme `livecontainer://source?url=<编码后的源地址>` 与设置 → 附加组件里的模块设置页。

## 目录结构

```
Sources/
  Entry.m              ObjC 入口：nightly 注册 AddOn；3.8.0 安装 UIKit hook
  Bridge.swift         URL Handler + 供 Entry.m 调用的 Swift 桥接类
  LegacyOverlay.swift  3.8.0 宿主覆盖层（查找 TabBar、覆盖源页、切换应用标签）
  L10n.swift           中/英双语文案
  Models.swift         数据模型、颜色/日期工具
  SourceLoader.swift   AltStore 源 JSON 解析
  SourceStore.swift    数据仓库、缓存、安装触发
  UIComponents.swift   图标、卡片、状态组件
  SourcesHomeView.swift   源首页（卡片、全局搜索）
  SourceDetailView.swift  源详情（头部 + 应用卡片）
  AllAppsView.swift       全部应用聚合页（筛选/排序/搜索）
  AppDetailSheet.swift    应用详情 + 版本历史
  AddSourceSheet.swift    添加/管理源
  AddOnSettingsView.swift nightly 设置页
scripts/build.sh       构建脚本（swiftc + clang，arm64 / iOS 16+）
.github/workflows/build.yml  GitHub Actions macOS 自动构建并发布 dylib
```

## 安装到 LiveContainer 3.8.0（稳定版）

### 第 1 步：拿到 CardSources.dylib

在仓库 **Releases** 下载最新 `CardSources.dylib`（也可在 Actions 运行页底部 Artifacts 下载 zip 后解压）。

**升级注意**：在更新本模块前，先把旧版 `CardSources.dylib` 从 `Tweaks/UIAddOns/` 删掉，只保留 `Tweaks/` 根目录里这一份，避免两份同时被加载。

**避免冲突**：如果你同时装了 `LC 源列表.dylib`（内部名 `LCSourcesGrid`）等也会接管「源」页面的模块，测本模块前先把它移出 `Tweaks/` 或改名为 `.disabled`，否则两个模块会叠在同一个页面上。

### 第 2 步：放到 Tweaks 根目录

通过「文件」App：

**我的 iPhone → LiveContainer → Tweaks → CardSources.dylib**

也就是 `LiveContainer/Documents/Tweaks/CardSources.dylib`。不要放在某个 App 自己的 tweak 文件夹里。

### 第 3 步：在 LiveContainer 里开启自注入

1. 设置 → 打开开发者模式（如果还没开）。
2. 在开发者选项里打开 **注入到 LiveContainer 自身**（`LCLoadTweaksToSelf`）。你其他放在根目录的模块能生效，说明这个开关已经开了。
3. 如需签名：在 Tweaks 标签页点右上角签名按钮（和你给其他模块签名一样）。
4. **完全上滑杀掉 LiveContainer 再重新打开**。

### 第 4 步：验证

打开底部「源」标签，应该变成新版卡片界面。如果还是旧界面，按顺序检查：

- 启动时有没有弹 **“Failed to load tweaks”**（有的话把文字发出来）；
- 设置里的「注入到 LiveContainer 自身」是否真的开着；
- 文件是否在 `Documents/Tweaks/CardSources.dylib` 且不是 `.disabled`；
- 是否强杀重启过（TweakLoader 只在启动时加载）。

## 安装到 LiveContainer nightly

1. 把 `CardSources.dylib` 放到 `Documents/Tweaks/UIAddOns/CardSources.dylib`。
2. 设置 → 附加组件：总开关开；**关闭内置的「源」（LCSourceManagerAddOn）**（避免抢走 `source` URL 处理）；确认外部列表里 `CardSources.dylib` 为开，点进去可打开「卡片源」设置页。
3. 强杀重启 LiveContainer。

## 测试清单

- [ ] 源首页：顶部「全部应用」卡片显示应用总数；已有源自动出现为卡片。
- [ ] `+` 添加源：支持不带 `https://` 的地址；重复/非法地址有提示；坏地址显示加载失败并可重试。
- [ ] 源详情：应用卡片显示图标、名称、`v版本 (build) · Bundle ID`、副标题/开发者、安装按钮；点卡片进入详情（介绍、截图、版本历史）。
- [ ] 源首页搜索框跨源搜索。
- [ ] 全部应用页：按源筛选、排序、页内搜索、下拉刷新。
- [ ] 点「安装」：切到「应用」标签并进入安装流程。
- [ ] 移除源有确认弹窗，不影响已安装的 App。
- [ ] 切到「应用」「Tweaks」「设置」标签时，新版源页覆盖层隐藏，不遮挡其他标签。

## 常见问题

- **3.8.0 不生效**：看上面第 4 步；绝大多数是 `LCLoadTweaksToSelf` 没开、文件没在 Tweaks 根目录、或没有强杀重启。
- **`Failed to load tweaks`**：通常是 dylib 未签名或架构不对；在 Tweaks 标签页用签名按钮重签后再重启，或把 `dlerror` 文字发我。
- **想恢复原版源页**：删除 `Tweaks/CardSources.dylib` 后重启即可。
- **放在 `Tweaks/` 根目录会不会影响里面运行的 App**：本模块在构造入口会检查 `NSUserDefaults.guestAppInfo`，在 guest App 进程里直接退出，只会在 LiveContainer 宿主进程生效。
- **应用（Apps）标签页样式**：3.8.0 的 Apps 标签由 LC 自身渲染，本模块只接管「源」标签，不改 Apps 标签。如果还想要卡片式应用列表，可另做一个覆盖 Apps 标签的宿主 tweak（同样是这个机制）。
