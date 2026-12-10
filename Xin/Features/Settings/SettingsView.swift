//
//  SettingsView.swift
//  Aidoku
//
//  Created by Skitty on 9/17/25.
//

import AidokuRunner
import Nuke
import StoreKit
import SwiftUI
import WebKit

/// Yomu 风格设置首页（v2）。
///
/// 结构与文案准绳：~/workspace/yomu-settings/settings-page-spec.md。
/// 全部中文文案直接用 Yomu zh-Hans 原文，不走 Aidoku 的 NSLocalizedString key
/// （旧 key 的译文与 Yomu 不一致，如“阅读/阅读器”“备份/备份与同步”）。
///
/// 搜索框：不用 .searchable——它默认 displayMode 是 .automatic，大标题下
/// 初始收起（须下拉才出现），且在 iOS 26 上经 UIHostingController 里的
/// NavigationStack 承载时真机不显示；改为常驻胶囊搜索框（与 Yomu 截图一致，
/// 与浏览页的胶囊搜索框同款做法），确定能显示。
///
/// 行图标：黑色线性 SF Symbols（皇冠是红色实心），不要 29pt 彩色方块。
/// 行高 50pt（图标 28pt＋上下各 11pt），分隔线起于文字左侧。
struct SettingsView: View {
    @State private var categoriesOnly: [String] = []
    @State private var categoriesAndGroups: [String] = []
    @State private var categoriesLoaded = false

    @StateObject private var dailyGoal = DailyGoalStore()

    @State private var searchText: String = ""
    @FocusState private var searchFocused: Bool

    @EnvironmentObject private var path: NavigationCoordinator
}

extension SettingsView {
    var body: some View {
        List {
            if searchText.isEmpty {
                homeSections
            } else {
                searchResultsSection
            }
        }
        .listStyle(.insetGrouped)
        .scrollBackgroundHiddenPlease()
        .background(YomuTheme.groupedBackground)
        .listSectionSpacingPlease(12)
        .scrollDismissesKeyboardInteractively()
        .navigationTitle("设置")
        // iOS 26 浮动 tab bar 会盖住列表底部：留出 tab bar 高度的滚动空间，
        // 让最后一行“关于”能完全滚到 tab bar 上方（v1 里它被 tab bar 遮住）。
        // 旧款 tab bar 本身占 safe area，不用额外留白。
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: tabBarBottomInset)
        }
        .overlay {
            if !searchText.isEmpty && filteredRows.isEmpty {
                UnavailableView.search(text: searchText)
            }
        }
        .settingPageContent(pageContentHandler)
        .settingCustomContent(customContentHandler)
        .task {
            await dailyGoal.refreshTodayPages()
        }
        .task {
            guard !categoriesLoaded else { return }
            await updateCategories()
        }
        .onReceive(NotificationCenter.default.publisher(for: .updateCategories)) { _ in
            Task {
                await updateCategories()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .updateHistory)) { _ in
            Task {
                await dailyGoal.refreshTodayPages()
            }
        }
    }

    /// 只有 iOS 26 iPhone 的浮动 tab bar 需要额外底部留白。
    /// 实测：tab bar 顶沿比 safe area 底沿高约 46pt，再留 26pt 余量。
    private var tabBarBottomInset: CGFloat {
        if #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom != .pad {
            72
        } else {
            0
        }
    }
}

// MARK: - 首页结构
extension SettingsView {
    @ContentBuilder
    private var homeSections: some View {
        // MARK: 常驻搜索框
        Section {
            searchCapsule
                .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 20))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }

        // MARK: 订阅
        Section {
            sectionHeaderRow("订阅")
        }
        Section {
            cardRows(subscriptionRows)
        }
        Section {
            footnoteRow("解锁翻译、追踪器、iCloud 同步、自动备份、隐身模式，Komga、Kavita、Jellyfin 和 OPDS 服务器等更多功能。")
        }

        // MARK: 通用
        Section {
            cardRows([generalRow])
        }

        // MARK: 阅读统计 / 书签 / 阅读笔记 / 生词本 / 词典 / 每日目标
        Section {
            cardRows(featureRows)
        }

        // MARK: 阅读器
        Section {
            cardRows([readerRow])
        }

        // MARK: 备份与同步 / 追踪器 / 关于
        Section {
            cardRows(bottomRows)
        }
    }

    @ContentBuilder
    private var searchResultsSection: some View {
        Section {
            ForEach(filteredRows.indices, id: \.self) { index in
                cardRow(for: filteredRows[index], isLast: index == filteredRows.count - 1)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(YomuTheme.cardBackground)
            }
        }
    }

    private var searchCapsule: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17))
                .foregroundStyle(Color(.systemGray))
            TextField("搜索设置", text: $searchText)
                .font(.system(size: 17))
                .focused($searchFocused)
                .submitLabel(.search)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color(.systemGray))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 20))
    }

    private func sectionHeaderRow(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(YomuTheme.secondaryText)
            .listRowInsets(EdgeInsets(top: 6, leading: 41, bottom: 0, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    private func footnoteRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(YomuTheme.secondaryText)
            .listRowInsets(EdgeInsets(top: 4, leading: 41, bottom: 4, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    @ContentBuilder
    private func cardRows(_ rows: [HomeRow]) -> some View {
        ForEach(rows.indices, id: \.self) { index in
            cardRow(for: rows[index], isLast: index == rows.count - 1)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(YomuTheme.cardBackground)
        }
    }

    /// 一行。分隔线手动画在行内（起于文字左侧），不用 List 默认分隔线。
    @ViewBuilder
    private func cardRow(for row: HomeRow, isLast: Bool) -> some View {
        switch row.destination {
            case .rate:
                Button {
                    SKStoreReviewController.requestReview()
                } label: {
                    cardRowLabel(for: row, isLast: isLast)
                }
                .buttonStyle(.plain)
            case .dailyGoal:
                cardRowLabel(for: row, isLast: isLast)
            default:
                NavigationLink {
                    destinationView(for: row.destination)
                } label: {
                    cardRowLabel(for: row, isLast: isLast)
                }
        }
    }

    private func cardRowLabel(for row: HomeRow, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                if let icon = row.icon {
                    Image(systemName: icon)
                        .font(.system(size: 22))
                        .foregroundStyle(row.iconColor ?? YomuTheme.bodyText)
                        .frame(width: 28, height: 28)
                }
                Text(row.title)
                    .foregroundStyle(row.titleColor ?? YomuTheme.bodyText)
                Spacer()
                if row.destination == .dailyGoal {
                    dailyGoalControls
                } else if row.destination == .rate {
                    // Button 行不会自动带 chevron，Yomu 截图里这行有 chevron，手画一个。
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
            .padding(.vertical, 11)
            if !isLast {
                // 分隔线起于文字左侧：有图标时 28 图标 + 14 间距，无图标时与文字对齐。
                Divider()
                    .padding(.leading, row.icon == nil ? 0 : 42)
            }
        }
        .contentShape(Rectangle())
    }

    /// 每日目标行的右侧：值＋灰色胶囊 - / + 步进器。
    private var dailyGoalControls: some View {
        HStack(spacing: 12) {
            Text(dailyGoal.valueText)
                .foregroundStyle(Color.secondary)
            HStack(spacing: 0) {
                Button {
                    dailyGoal.decrease()
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(dailyGoal.isOff ? Color.secondary : YomuTheme.bodyText)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .disabled(dailyGoal.isOff)
                Divider()
                    .frame(width: 1, height: 20)
                Button {
                    dailyGoal.increase()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(YomuTheme.bodyText)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
            }
            .background(Color(.systemGray5), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func destinationView(for destination: HomeDestination) -> some View {
        switch destination {
            case .premium:
                PremiumIntroView()
            case .redeem:
                RedeemCodeView()
            case .rate, .dailyGoal:
                EmptyView()
            case .general:
                GeneralSettingsView(onChange: onSettingChange)
            case .stats:
                ReadingStatsView()
            case .bookmarks:
                BookmarksListView()
            case .notes:
                ReadingNotesView()
            case .words:
                if #available(iOS 18.0, *) {
                    DictionaryVocabListView().environmentObject(path)
                }
            case .dictionary:
                if #available(iOS 18.0, *) {
                    DictionaryListView()
                }
            case .reader:
                pageDestination(for: readerSetting)
            case .backup:
                pageDestination(for: backupsSetting)
            case .trackers:
                pageDestination(for: trackingSetting)
            case .about:
                pageDestination(for: aboutSetting)
        }
    }

    /// 现有 Setting 子页（阅读器、备份、追踪器、关于）的目的地。
    /// 内容由 pageContentHandler 按 key 解析（Backups/Tracking/About），
    /// 阅读器直接渲染 readerSettings 的 Setting 列表。
    @ViewBuilder
    private func pageDestination(for setting: Setting) -> some View {
        if case let .page(page) = setting.value {
            SettingPageDestination(setting: setting, onChange: onSettingChange, value: page)
                .settingPageContent(pageContentHandler)
                .settingCustomContent(customContentHandler)
        }
    }

    private var readerSetting: Setting {
        .init(title: "阅读器", value: .page(.init(items: Settings.readerSettingsPage, inlineTitle: true)))
    }

    private var backupsSetting: Setting {
        .init(key: "Backups", title: "备份与同步", value: .page(.init(items: [], inlineTitle: true)))
    }

    private var trackingSetting: Setting {
        .init(key: "Tracking", title: "追踪器", value: .page(.init(items: [], inlineTitle: true)))
    }

    private var aboutSetting: Setting {
        .init(key: "About", title: "关于", value: .page(.init(items: [], inlineTitle: true)))
    }
}

// MARK: - 行定义
extension SettingsView {
    private enum HomeDestination {
        case premium
        case redeem
        case rate
        case general
        case stats
        case bookmarks
        case notes
        case words
        case dictionary
        case dailyGoal
        case reader
        case backup
        case trackers
        case about
    }

    private struct HomeRow {
        let title: String
        let icon: String?
        let iconColor: Color?
        let titleColor: Color?
        let destination: HomeDestination
        let keywords: String

        init(
            title: String,
            icon: String? = nil,
            iconColor: Color? = nil,
            titleColor: Color? = nil,
            destination: HomeDestination,
            keywords: String = ""
        ) {
            self.title = title
            self.icon = icon
            self.iconColor = iconColor
            self.titleColor = titleColor
            self.destination = destination
            self.keywords = keywords
        }
    }

    private var subscriptionRows: [HomeRow] {
        [
            .init(
                title: "升级高级会员",
                icon: "crown.fill",
                iconColor: YomuTheme.accent,
                titleColor: YomuTheme.accent,
                destination: .premium,
                keywords: "高级 会员 订阅 Pro"
            ),
            .init(title: "兑换代码", icon: "gift", destination: .redeem, keywords: "兑换 代码 礼物"),
            .init(title: "给 Xin 评分", icon: "star", destination: .rate, keywords: "评分 评价"),
        ]
    }

    private var generalRow: HomeRow {
        .init(title: "通用", icon: "gearshape", destination: .general, keywords: "通用 18+ 隐身 隐私")
    }

    private var featureRows: [HomeRow] {
        var rows: [HomeRow] = [
            .init(title: "阅读统计", icon: "chart.bar", destination: .stats, keywords: "统计 阅读 页数 时长"),
            .init(title: "书签", icon: "bookmark.fill", destination: .bookmarks, keywords: "书签 收藏 位置"),
            // 截图里的图标是引号＋横线（text.quote），不是气泡（quote.bubble）。
            .init(title: "阅读笔记", icon: "text.quote", destination: .notes, keywords: "笔记 批注"),
        ]
        if #available(iOS 18.0, *) {
            // 词典与生词本页本身只支持 iOS 18+（DictionaryListView 有 @available）。
            rows.append(.init(title: "生词本", icon: "book", destination: .words, keywords: "生词 词汇 单词"))
            // 截图里的词典图标是带横线的合起来的书（text.book.closed）。
            rows.append(.init(title: "词典", icon: "text.book.closed", destination: .dictionary, keywords: "词典 查词"))
        }
        rows.append(.init(title: "每日目标", icon: "target", destination: .dailyGoal, keywords: "目标 打卡 每天"))
        return rows
    }

    private var readerRow: HomeRow {
        .init(title: "阅读器", icon: "book.pages", destination: .reader, keywords: "阅读器 阅读")
    }

    private var bottomRows: [HomeRow] {
        // 备份与同步、追踪器、关于在 Yomu 截图里位于折叠线以下，图标未证实，先不画图标。
        [
            .init(title: "备份与同步", destination: .backup, keywords: "备份 同步 恢复"),
            .init(title: "追踪器", destination: .trackers, keywords: "追踪 同步 进度"),
            .init(title: "关于", destination: .about, keywords: "关于 版本"),
        ]
    }

    /// 搜索范围：首页全部行＋通用内页里的行（搜到后进通用页）。
    private var allSearchableRows: [HomeRow] {
        subscriptionRows + [generalRow] + featureRows + [readerRow] + bottomRows + [
            .init(title: "显示 18+ 来源", destination: .general, keywords: "18+ 成人 来源"),
            .init(title: "隐身模式", destination: .general, keywords: "隐身 隐私 历史"),
            .init(title: "iCloud 同步", destination: .general, keywords: "iCloud 同步 云"),
            .init(title: "隐私", destination: .general, keywords: "隐私 数据"),
            .init(title: "外观", destination: .general, keywords: "外观 主题 浅色 深色"),
            .init(title: "书库", destination: .general, keywords: "书库 分类"),
            .init(title: "下载", destination: .general, keywords: "下载 离线"),
            .init(title: "高级", destination: .general, keywords: "高级 日志 缓存 重置"),
        ]
    }

    private var filteredRows: [HomeRow] {
        guard !searchText.isEmpty else { return [] }
        let query = searchText.lowercased()
        return allSearchableRows.filter {
            $0.title.lowercased().contains(query) || $0.keywords.lowercased().contains(query)
        }
    }
}

extension SettingsView {
    func updateCategories() async {
        let (categoriesOnly, categoriesAndGroups) = await CoreDataManager.shared.container.performBackgroundTask { context in
            (
                CoreDataManager.shared.getCategoryTitles(context: context),
                CoreDataManager.shared.getCategoryTitles(excludeFilterGroups: false, context: context)
            )
        }

        self.categoriesOnly = categoriesOnly
        self.categoriesAndGroups = categoriesAndGroups
        self.categoriesLoaded = true

        if
            let selected = AppSettings.library.defaultCategory.get(),
            !selected.isEmpty && selected != "none" && !categoriesOnly.contains(selected)
        {
            AppSettings.library.defaultCategory.reset()
        }
    }

    func onSettingChange(_ key: String) {
        switch key {
            case AppSettings.browse.showAdultContent.key:
                AppDelegate.applyAdultContentFilter()

            case AppSettings.appearance.appearance.key, AppSettings.appearance.useSystemAppearance.key:
                if !AppSettings.appearance.useSystemAppearance.get() {
                    if AppSettings.appearance.appearance.get() == 0 {
                        UIApplication.shared.firstKeyWindow?.overrideUserInterfaceStyle = .light
                    } else {
                        UIApplication.shared.firstKeyWindow?.overrideUserInterfaceStyle = .dark
                    }
                } else {
                    UIApplication.shared.firstKeyWindow?.overrideUserInterfaceStyle = .unspecified
                }

            case "Logs.logServer":
                Task {
                    let url = UserDefaults.standard.string(forKey: "Logs.logServer").flatMap(URL.init)
                    await LogManager.logger.store.setStreamUrl(url)
                }
            case "Logs.export":
                Task {
                    let url = await LogManager.export()
                    let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                    guard let sourceView = path.rootViewController?.view else { return }
                    vc.popoverPresentationController?.sourceView = sourceView
                    path.present(vc)
                }
            case "Logs.display":
                path.push(LogViewController())

            case "Advanced.clearTrackedManga":
                confirmAction(
                    title: NSLocalizedString("CLEAR_TRACKED_MANGA"),
                    message: NSLocalizedString("CLEAR_TRACKED_MANGA_TEXT")
                ) {
                    Task {
                        await CoreDataManager.shared.container.performBackgroundTask { context in
                            CoreDataManager.shared.clearTracks(context: context)
                            try? context.save()
                        }
                    }
                }
            case "Advanced.clearNetworkCache":
                var totalCacheSize = URLCache.shared.currentDiskUsage
                if let nukeCache = ImagePipeline.shared.configuration.dataCache as? DataCache {
                    totalCacheSize += nukeCache.totalSize
                }
                let message = NSLocalizedString("CLEAR_NETWORK_CACHE_TEXT")
                    + "\n\n"
                    + String(
                        format: NSLocalizedString("CACHE_SIZE_%@"),
                        ByteCountFormatter.string(fromByteCount: Int64(totalCacheSize), countStyle: .file)
                    )

                confirmAction(
                    title: NSLocalizedString("CLEAR_NETWORK_CACHE"),
                    message: message
                ) {
                    Task {
                        await self.clearNetworkCache()
                    }
                }
            case "Advanced.clearReadHistory":
                confirmAction(
                    title: NSLocalizedString("CLEAR_READ_HISTORY"),
                    message: NSLocalizedString("CLEAR_READ_HISTORY_TEXT")
                ) {
                    Task {
                        await CoreDataManager.shared.container.performBackgroundTask { context in
                            CoreDataManager.shared.clearHistory(context: context)
                            try? context.save()
                        }
                        NotificationCenter.default.post(name: .updateHistory, object: nil)
                    }
                }
            case "Advanced.clearExcludingLibrary":
                confirmAction(
                    title: NSLocalizedString("CLEAR_EXCLUDING_LIBRARY"),
                    message: NSLocalizedString("CLEAR_EXCLUDING_LIBRARY_TEXT")
                ) {
                    Task {
                        await CoreDataManager.shared.container.performBackgroundTask { context in
                            CoreDataManager.shared.clearHistoryExcludingLibrary(context: context)
                            try? context.save()
                        }
                        NotificationCenter.default.post(name: .updateHistory, object: nil)
                    }
                }
            case "Advanced.migrateHistory":
                confirmAction(
                    title: "Migrate Chapter History",
                    // swiftlint:disable:next line_length
                    message: "This will migrate leftover reading history from old versions that are not currently linked with stored chapters in the local database. This should've happened automatically upon updating, but if it didn't complete, it can be re-executed this way."
                ) {
                    Task {
                        UIApplication.shared.appDelegate?.showLoadingIndicator(style: .progress)
                        await CoreDataManager.shared.migrateChapterHistory { progress in
                            Task { @MainActor in
                                UIApplication.shared.appDelegate?.indicatorProgress = progress
                            }
                        }
                        NotificationCenter.default.post(name: .updateLibrary, object: nil)
                        await UIApplication.shared.appDelegate?.hideLoadingIndicator()
                    }
                }
            case "Advanced.resetSettings":
                confirmAction(
                    title: NSLocalizedString("RESET_SETTINGS"),
                    message: NSLocalizedString("RESET_SETTINGS_TEXT")
                ) {
                    self.resetSettings()
                }
            case "Advanced.reset":
                confirmAction(
                    title: NSLocalizedString("RESET"),
                    message: NSLocalizedString("RESET_TEXT")
                ) {
                    UIApplication.shared.appDelegate?.showLoadingIndicator()
                    Task {
                        resetSettings()
                        await clearNetworkCache()
                        await CoreDataManager.shared.container.performBackgroundTask { context in
                            CoreDataManager.shared.clearLibrary(context: context)
                            CoreDataManager.shared.clearManga(context: context)
                            CoreDataManager.shared.clearHistory(context: context)
                            CoreDataManager.shared.clearChapters(context: context)
                            CoreDataManager.shared.clearCategories(context: context)
                            CoreDataManager.shared.clearTracks(context: context)
                            try? context.save()
                        }
                        await SourceManager.shared.clearSources()
                        await SourceManager.shared.clearSourceLists()
                        await YearInReviewManager.shared.clear()
                        NotificationCenter.default.post(name: .updateLibrary, object: nil)
                        NotificationCenter.default.post(name: .updateHistory, object: nil)
                        NotificationCenter.default.post(name: .updateTrackers, object: nil)
                        NotificationCenter.default.post(name: .updateCategories, object: nil)
                        await UIApplication.shared.appDelegate?.hideLoadingIndicator()
                    }
                }
            default:
                break
        }
    }

    @ContentBuilder
    func pageContentHandler(_ key: String) -> (some View)? {
        if key == "Library.categories" {
            CategoriesView(categories: $categoriesOnly)
        } else if key == "Library.filterGroups" {
            FilterGroupsView()
        } else if key == "Reader.tapZones" {
            TapZonesSelectView()
        } else if key == "Reader.upscalingModels" {
            UpscaleModelListView()
        } else if key == "Dictionary.dictionaries" {
            if #available(iOS 18.0, *) {
                DictionaryListView()
            }
        } else if key == "Dictionary.vocabulary" {
            if #available(iOS 18.0, *) {
                DictionaryVocabListView().environmentObject(path)
            }
        } else if key == "Tracking" {
            SettingsTrackingView()
        } else if key == "About" {
            SettingsAboutView()
        } else if key == "Insights" {
            InsightsView()
        } else if key == "SourceLists" {
            SourceListsView()
        } else if key == "Backups" {
            BackupsView().environmentObject(path)
        } else if key == "Downloads" {
            DownloadsView().environmentObject(path)
        }
    }

    @ContentBuilder
    func customContentHandler(_ setting: Setting) -> some View {
        if setting.key == AppSettings.appearance.layout.key {
            LayoutSettingView()
        } else if setting.key == AppSettings.library.defaultCategory.key {
            CategorySelectSettingView(setting: setting, categories: $categoriesOnly)
        } else if setting.key == AppSettings.library.lockedCategories.key {
            CategoryMultiSelectSettingView(setting: setting, categories: $categoriesAndGroups, authToOpen: true)
        } else if setting.key == AppSettings.library.excludedUpdateCategories.key {
            CategoryMultiSelectSettingView(setting: setting, categories: $categoriesOnly, authToOpen: false)
        }
    }
}

extension SettingsView {
    func confirmAction(
        title: String,
        message: String,
        continueActionName: String = NSLocalizedString("CONTINUE"),
        destructive: Bool = true,
        proceed: @escaping () -> Void
    ) {
        let alertView = UIAlertController(
            title: title,
            message: message,
            preferredStyle: UIDevice.current.userInterfaceIdiom == .pad ? .alert : .actionSheet
        )

        let action = UIAlertAction(title: continueActionName, style: destructive ? .destructive : .default) { _ in proceed() }
        alertView.addAction(action)

        alertView.addAction(UIAlertAction(title: NSLocalizedString("CANCEL"), style: .cancel))
        path.present(alertView, animated: true)
    }

    func clearNetworkCache() async {
        URLCache.shared.removeAllCachedResponses()
        HTTPCookieStorage.shared.removeCookies(since: Date.distantPast)
        await WKWebsiteDataStore.default().clearRecords()

        // clear disk cache
        if let dataCache = ImagePipeline.shared.configuration.dataCache as? DataCache {
            dataCache.removeAll()
        }
        // clear memory cache
        if let imageCache = ImagePipeline.shared.configuration.imageCache as? Nuke.ImageCache {
            imageCache.removeAll()
        }
    }

    func resetSettings() {
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
    }
}

private struct LayoutSettingView: View {
    @State private var selection: AppearanceSettings.Layout
    @State private var showCustomSettings: Bool

    init() {
        let layout = AppSettings.appearance.layout.get()
        self._selection = State(initialValue: layout)
        self._showCustomSettings = State(initialValue: layout == .custom)
    }

    var body: some View {
        Group {
            HStack(spacing: 48) {
                ForEach(AppearanceSettings.Layout.allCases, id: \.self) { layout in
                    let selected = layout == selection
                    Button {
                        selection = layout
                        withAnimation {
                            showCustomSettings = layout == .custom
                        }
                    } label: {
                        VStack(spacing: 10) {
                            Image(layout.imageName)
                                .resizable()
                                .renderingMode(.template)
                                .foregroundStyle(Color(uiColor: selected ? .tintColor : .systemGray))
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 82)

                            Text(layout.title)
                                .foregroundStyle(Color(uiColor: .label))

                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .imageScale(.large)
                                .foregroundStyle(Color(uiColor: selected ? .tintColor : .secondarySystemFill))
                                .transaction { t in
                                    t.animation = nil // disable fade when switching on/off custom
                                }
                        }
                    }
                    .buttonStyle(NoButtonStyle())
                    .transaction { t in
                        t.animation = nil
                    }
                }
            }
            .frame(maxWidth: .infinity)

            if showCustomSettings {
                SettingView(setting: .init(
                    key: AppSettings.appearance.customPortraitRows.key,
                    title: NSLocalizedString("PORTRAIT_ROWS"),
                    value: .stepper(.init(minimumValue: 1, maximumValue: 15))
                ))
                SettingView(setting: .init(
                    key: AppSettings.appearance.customLandscapeRows.key,
                    title: NSLocalizedString("LANDSCAPE_ROWS"),
                    value: .stepper(.init(minimumValue: 1, maximumValue: 15))
                ))
            }
        }
        .onChange(of: selection) { newValue in
            AppSettings.appearance.layout.set(newValue)
        }
    }

    private struct NoButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
        }
    }
}

private struct CategorySelectSettingView: View {
    let setting: Setting
    @Binding var categories: [String]

    var body: some View {
        let newSetting = {
            var setting = setting
            setting.value = .select(.init(
                values: ["", "none"] + categories,
                titles: [
                    NSLocalizedString("ALWAYS_ASK"),
                    NSLocalizedString("NONE")
                ] + categories
            ))
            return setting
        }()

        SettingView(setting: newSetting)
            .id(categories)
    }
}

private struct CategoryMultiSelectSettingView: View {
    let setting: Setting
    @Binding var categories: [String]
    let authToOpen: Bool

    var body: some View {
        let newSetting = {
            var setting = setting
            setting.value = .multiselect(.init(
                values: categories,
                authToOpen: authToOpen
            ))
            return setting
        }()

        SettingView(setting: newSetting)
            .id(categories)
    }
}
