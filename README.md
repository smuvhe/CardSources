# CardSources —— LiveContainer「源」页面卡片重制版（UIAddOns dylib）

一个外部 AddOn（`.dylib`）模块，用来替换 LiveContainer（nightly，含 `UIAddOns` 机制）的「源」标签页。
基于官方 `LCUITweakHelper` 的公开注册接口（`registerTabBarItem` / `registerURLHandlerForHost` / `registerSettingsPage`），不注入 guest App。

> 适用于 LiveContainer **nightly**（2026-12-26 之后，带 `Documents/Tweaks/UIAddOns` 机制）。
> 3.8.0 没有 AddOn 机制，不支持本模块。

## 功能（方案 C：两级结构 + 聚合 + 全局搜索）

- **源首页**：顶部「全部应用」聚合入口卡片；下面是源卡片列表（图标、名称、副标题、应用数量、最近更新时间、加载/错误状态）。
- **源详情**：源头部卡片（图标、名称、简介、官网、应用数、地址）；源内应用以**卡片**形式列出（图标、名称、Beta 标记、`v版本 (build) · Bundle ID`、副标题/开发者、安装按钮）。
- **应用详情**（半屏/全屏 Sheet）：图标、开发者、版本/大小、Bundle ID、介绍、截图横滑、**版本历史**（每个版本可单独安装）。
- **全部应用聚合页**：跨源聚合、按源筛选 chips、排序（最近更新 / 名称 / 来源）、页内搜索、下拉刷新。
- **全局搜索**：源首页搜索框直接跨源搜索应用名 / Bundle ID / 开发者 / 副标题 / 源名。
- **添加源**：`+` 打开添加页，输入 URL 添加；支持 AltStore / SideStore 源 JSON；列表内删除（确认）、错误提示。
- **安装**：复用 LiveContainer 自身的安装流程（切换到「应用」标签并发送 `InstallAppNotification`）。
- **数据兼容**：沿用内置源管理器的存储键 `LCAltStoreSourceURLs` 和缓存目录 `AltStoreSourceCache`，已有源和缓存自动保留。
- **设置页**：设置 → 附加组件 → 点击 CardSources.dylib 可查看统计、刷新全部、清除缓存。
- **URL Scheme**：`livecontainer://source?url=<编码后的源地址>` 可直接添加源。

## 目录结构

```
Sources/
  Entry.m              ObjC 入口（__attribute__((constructor))，向 LCUITweakHelper 注册）
  Bridge.swift         URL Handler + 供 Entry.m 调用的 Swift 桥接类
  L10n.swift           中/英双语文案
  Models.swift         数据模型、颜色/日期工具
  SourceLoader.swift   AltStore 源 JSON 解析
  SourceStore.swift    数据仓库、缓存、安装触发
  UIComponents.swift   图标、卡片、状态组件
  SourcesHomeView.swift   源首页（卡片、全局搜索、深链）
  SourceDetailView.swift  源详情（头部 + 应用卡片）
  AllAppsView.swift       全部应用聚合页（筛选/排序/搜索）
  AppDetailSheet.swift    应用详情 + 版本历史
  AddSourceSheet.swift    添加/管理源
  AddOnSettingsView.swift 模块设置页
scripts/build.sh       构建脚本（swiftc + clang，arm64 / iOS 16+）
.github/workflows/build.yml  GitHub Actions macOS 自动构建并上传 dylib
```

## 一步一步：从推到装

### 第 1 步：在 GitHub 建一个空仓库并推送

1. 打开 <https://github.com/new>，仓库名例如 `CardSources`，选 **Public**（公开仓库的 macOS Actions 免费），**不要**勾选 “Add a README”等初始化选项，点 Create repository。
2. 在本目录打开终端（PowerShell 或 Git Bash），执行（把 `<你的用户名>` 换成你的 GitHub 用户名）：

```powershell
cd "E:\python源代码\OpenCode\livecontainer-source-addon"
git init
git add .
git commit -m "feat: CardSources UIAddOn (card-style sources page)"
git branch -M main
git remote add origin git@github.com:<你的用户名>/CardSources.git
git push -u origin main
```

（如果 SSH 没配好，用 HTTPS：`git remote add origin https://github.com/<你的用户名>/CardSources.git`，push 时按提示登录。）

推送后 GitHub 会自动触发 **Build CardSources AddOn** 工作流（`.github/workflows/build.yml`）。

### 第 2 步：下载构建产物

方式 A（推荐，直接出现在 Releases）：
1. 仓库页面 → **Actions** → 左侧点 **Build CardSources AddOn** → 右侧 **Run workflow** → 选 `main` → **Run workflow**。
   （或者发标签：`git tag v1.0.0 && git push origin v1.0.0`，会创建正式版 Release。）
2. 等运行变绿后，打开仓库首页右侧 **Releases** → 点 `CardSources nightly`（或你的版本号）→ 在 Assets 里直接下载 `CardSources.dylib`。

方式 B（Actions Artifact，需要登录 GitHub，90 天后过期）：
1. 仓库页面 → **Actions** → 点最新一次 **Build CardSources AddOn**。
2. 页面底部 **Artifacts** → 下载 `CardSources.dylib`（zip，解压得到 `CardSources.dylib`）。

本地没有 Mac/Xcode 也能构建，构建在 GitHub 的 macOS runner 上完成（用 Xcode 自带的 iOS SDK 和 `swiftc`/`clang`）。

### 第 3 步：把 dylib 放到 iPhone

1. 在 iPhone 上打开「文件」App → 「浏览」→ 「我的 iPhone」→ **LiveContainer** → `Tweaks`。
   - 若没有 `UIAddOns` 文件夹，进入 `Tweaks` 后新建文件夹，命名为 **`UIAddOns`**（大小写一致）。
2. 把解压出的 `CardSources.dylib` 放进 `Tweaks/UIAddOns/`。
   - 可用「文件」App 直接拷贝；或通过 iCloud Drive / 爱思助手 / Filza 等工具放到
     `LiveContainer/Documents/Tweaks/UIAddOns/CardSources.dylib`。

### 第 4 步：在 LiveContainer 里启用

1. 打开 LiveContainer → **设置 → 附加组件（Add-ons）**：
   - 确认顶部「启用附加组件」总开关为开；
   - **关闭内置的「源」（LCSourceManagerAddOn）开关**（重要：否则内置模块会覆盖我们的 `livecontainer://source` URL 处理）；
   - 在「外部」列表应能看到 `CardSources.dylib`，且开关为开（开关即文件名后缀 `.disabled`，开=无后缀）。
   - 点 `CardSources.dylib` 可进入模块设置页（看到它说明模块已加载）。
2. **完全上滑关闭 LiveContainer 再重新打开**（附加组件只在启动时 `dlopen` 加载）。
3. 底部标签栏的「源」即为新版卡片界面。

## 测试清单

- [ ] 源首页：顶部「全部应用」卡片显示应用总数；已有源自动出现为卡片（图标、名称、副标题、应用数、最近更新）。
- [ ] `+` 添加一个源（例如带 `apps` 的 AltStore 源 JSON），无 `https://` 自动补全；重复/非法地址有提示；坏地址显示加载失败并可重试。
- [ ] 源详情：应用卡片显示图标、名称、`v版本 (build) · Bundle ID`、副标题/开发者、安装按钮；点卡片进入详情（介绍、截图、版本历史、按版本安装）。
- [ ] 源首页搜索框：输入应用名 / Bundle ID / 开发者，显示跨源结果卡片。
- [ ] 全部应用页：按源筛选、排序（最近更新 / 名称 / 来源）、页内搜索、下拉刷新。
- [ ] 点「安装」：自动切到「应用」标签并进入安装流程（与内置源页一致）。
- [ ] `livecontainer://source?url=<URL编码的源地址>`：切到源页并添加该源。
- [ ] 设置 → 附加组件 → 点 `CardSources.dylib`：设置页可打开，可刷新全部/清缓存。
- [ ] 移除源有确认弹窗；移除后不影响已安装的 App。

## 常见问题

- **Actions 构建失败**：点开失败步骤，把最后 30 行日志发我（大概率是 Swift 编译细节，改一处重推即可）。
- **重启后还是旧源页**：检查 `CardSources.dylib` 是否在 `Tweaks/UIAddOns/` 且没有 `.disabled` 后缀；确认已强杀重启 LiveContainer；确认内置「源」模块已关闭。
- **启动时报 dylib 加载错误**：通常是 iOS 版本低于 16（本模块按 iOS 16.0 编译）或文件放错目录/未签名；把 TweakLoader 弹窗里的 `dlerror` 文本发我。
- **想恢复原版源页**：设置 → 附加组件里重新打开内置「源」，并关闭 `CardSources.dylib`，重启即可。

## 说明

- 本模块为外部 AddOn，只运行在 LiveContainer 主进程内，不进入 guest App，不修改 LiveContainer 安装包。
- 应用「安装」按钮只是复用 LiveContainer 自身的安装流程（发 `InstallAppNotification`），不绕过任何签名/安装机制。
- 「应用」标签页（Apps）的标签 ID `apps` 被 LiveContainer 保留，AddOn API 无法替换它；如果还想要「卡片式应用列表」标签，可以作为第二个附加标签页另做一个模块。
