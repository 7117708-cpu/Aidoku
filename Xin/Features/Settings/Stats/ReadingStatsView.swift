
//
//  ReadingStatsView.swift
//  Xin
//
//  Yomu 风格阅读统计页（设置 → 阅读统计）。
//  文案准绳：~/workspace/yomu-settings/settings-page-spec.md
//  （`清除阅读统计` / `清除所有阅读统计？`）与 strings-zh.json
//  （`Reading Stats` → 阅读统计、`Pages Read` → 已读页数）。
//
//  数据来源（全部是已真实记录的数据，不编假数据）：
//  - 阅读会话 ReadingSessionObject：阅读器在进入章节时记下开始时间，
//    离开/保存进度时记下结束时间与本次读过的去重页数
//    （ReaderViewController.saveReadingSession → HistoryManager.addSession）。
//    字段：startDate / endDate / pagesRead，关联的 HistoryObject 提供
//    sourceId / mangaId / chapterId / total（章节总页数）/ completed。
//  - 阅读时长 = endDate − startDate 的实测值，不是估算。
//  - 注意：只有“会话记录功能上线后、非隐身模式下、有实际翻页”的阅读才有
//    会话；更早的阅读历史、隐身模式阅读、只打开未翻页的章节都没有会话，
//    因此统计从有会话的第一天算起，累计值可能小于全部阅读历史。
//
//  统计口径（与 CoreDataManager.getChapterYearlyReadingData 保持一致）：
//  - 页数：所选时段内全部会话的 pagesRead 之和。
//  - 漫画数：所选时段内有会话的去重漫画（sourceId + mangaId）。
//  - 章节数：所选时段内“读完”的去重章节——该章节在时段内的会话页数之和
//    ≥ 章节总页数（total > 0 时），或其 HistoryObject.completed 为真。
//    只翻了几页就离开的章节不计入章节数（但计入页数与漫画数）。
//    跨时段边界读完的章节可能在两个时段都不计入，这是口径的已知边界。
//  - 阅读时长：所选时段内全部会话的 endDate − startDate 之和。
//  - 时段：今天 = 当天 0 点至今；本周 = 本日历周；本月 = 本日历月。
//  - 连续阅读天数：按 endDate 去重得到有阅读的日子，与
//    CoreDataManager.getStreakLengths 同规则（至少连续 2 天才算，
//    当前连续仅当最后有阅读的一天是今天或昨天）。
//
//  清除：只删 ReadingSessionObject（CoreDataManager.clearSessions），
//  阅读进度/完成标记/历史记录（HistoryObject）与书库完全不受影响。
//  清除后本页与 Insights 页的统计、连续天数、热力图都会归零（它们都由
//  会话算出），且不可恢复。
//
//  兼容：最低支持 iOS 15.0。只用 iOS 15 可用 API；
//  不用裸 .scrollContentBackground(（改用 ScrollView，不走 List）
//  与 NavigationStack（导航由设置页的 PlatformNavigationStack 提供）。
//  新文案直接用中文字符串（本文件是唯一新增处，Localizable.strings 不在
//  本次改动范围；用新 UPPER_SNAKE key 反而会在中文环境显示 key 本身）；
//  已有翻译的词（页/系列/小时/章节/本月/今年/所有时间/清除/取消）
//  复用现有 NSLocalizedString key。
//

import SwiftUI

struct ReadingStatsView: View {

    // MARK: - 数据

    /// 一条阅读会话的轻量快照（后台取数后在主线程聚合用）。
    struct SessionSnapshot: Sendable {
        let endDate: Date
        let pagesRead: Int
        let duration: TimeInterval
        let sourceId: String
        let mangaId: String
        let chapterId: String
        let totalPages: Int
        let completed: Bool
    }

    /// 时段聚合结果。
    struct PeriodStats {
        var seriesCount = 0
        var chaptersRead = 0
        var pagesRead = 0
        var duration: TimeInterval = 0

        var isEmpty: Bool { seriesCount == 0 && pagesRead == 0 && duration == 0 }
    }

    enum Period: String, CaseIterable {
        case day
        case week
        case month

        var title: String {
            switch self {
                case .day: return "今天"
                case .week: return "本周"
                case .month: return "本月"
            }
        }

        /// 本时段的日期区间（左闭右开）。本周/本月按当前日历。
        func dateInterval(now: Date = Date()) -> DateInterval? {
            let calendar = Calendar.current
            switch self {
                case .day: return calendar.dateInterval(of: .day, for: now)
                case .week: return calendar.dateInterval(of: .weekOfYear, for: now)
                case .month: return calendar.dateInterval(of: .month, for: now)
            }
        }
    }

    // MARK: - 状态

    @State private var sessions: [SessionSnapshot]?
    @State private var selectedPeriod: Period = .day
    @State private var showClearConfirm = false
    @State private var isClearing = false

    /// 仅供预览/测试注入数据；正式入口用无参 init，后台拉取真实会话。
    init(previewSessions: [SessionSnapshot]? = nil) {
        _sessions = State(initialValue: previewSessions)
    }

    // MARK: - 派生数据

    private var periodStats: PeriodStats {
        guard let sessions, let interval = selectedPeriod.dateInterval() else { return .init() }
        return Self.aggregate(sessions: sessions, in: interval)
    }

    private var allTimeStats: PeriodStats {
        guard let sessions else { return .init() }
        return Self.aggregate(sessions: sessions, in: nil)
    }

    /// 最近 7 天（含今天）每天读过的页数，顺序从 6 天前到今天。
    private var lastSevenDays: [(date: Date, pages: Int)] {
        guard let sessions else { return [] }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset - 6, to: today)!
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day)!
            let pages = sessions
                .filter { $0.endDate >= day && $0.endDate < nextDay }
                .reduce(0) { $0 + $1.pagesRead }
            return (date: day, pages: pages)
        }
    }

    private var lastSevenDaysTotalPages: Int {
        lastSevenDays.reduce(0) { $0 + $1.pages }
    }

    private var streaks: (current: Int, longest: Int) {
        guard let sessions else { return (0, 0) }
        return Self.streakLengths(days: Set(sessions.map { Calendar.current.startOfDay(for: $0.endDate) }))
    }

    // MARK: - 视图

    var body: some View {
        ZStack {
            YomuTheme.groupedBackground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    periodPicker

                    if let sessions {
                        if sessions.isEmpty {
                            emptyState
                        } else {
                            statsCard
                            weeklyChartCard
                            allTimeCard
                            clearCard
                        }
                    } else {
                        ProgressView()
                            .padding(.top, 40)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("阅读统计")
        .navigationBarTitleDisplayMode(.large)
        .task {
            if sessions == nil {
                await loadSessions()
            }
        }
        .confirmationDialogOrAlert("清除所有阅读统计？", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button(NSLocalizedString("CLEAR"), role: .destructive) {
                Task { await clearStats() }
            }
        } message: {
            Text("清除后，阅读统计、连续阅读天数与近 7 天图表都会清空，且无法恢复。阅读进度与历史记录不受影响。")
        }
    }

    // MARK: - 子视图

    var periodPicker: some View {
        Picker("", selection: $selectedPeriod) {
            ForEach(Period.allCases, id: \.self) { period in
                Text(period.title).tag(period)
            }
        }
        .pickerStyle(.segmented)
    }

    var statsCard: some View {
        let stats = periodStats
        return VStack(alignment: .leading, spacing: 12) {
            Text(selectedPeriod.title)
                .font(YomuTheme.sectionLabel())
                .foregroundStyle(YomuTheme.secondaryText)
                .padding(.leading, 4)

            YomuTheme.cardBackground
                .asCard {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8)
                        ],
                        spacing: 16
                    ) {
                        statTile(
                            value: "\(stats.seriesCount)",
                            label: NSLocalizedString("SERIES_PLURAL")
                        )
                        statTile(
                            value: "\(stats.chaptersRead)",
                            label: NSLocalizedString("CHAPTER_PLURAL")
                        )
                        statTile(
                            value: "\(stats.pagesRead)",
                            label: NSLocalizedString("PAGE_PLURAL")
                        )
                        statTile(
                            value: Self.formatDuration(stats.duration),
                            label: "阅读时长"
                        )
                    }
                    .padding(16)
                }
        }
    }

    func statTile(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 28).weight(.bold))
                .foregroundStyle(YomuTheme.bodyText)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(YomuTheme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    var weeklyChartCard: some View {
        let days = lastSevenDays
        let pagesLabel = NSLocalizedString("PAGE_PLURAL")
        let maxPages = max(1, days.map(\.pages).max() ?? 0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("最近 7 天")
                    .font(YomuTheme.sectionLabel())
                    .foregroundStyle(YomuTheme.secondaryText)
                Spacer()
                Text("共 \(lastSevenDaysTotalPages) \(pagesLabel)")
                    .font(.subheadline)
                    .foregroundStyle(YomuTheme.secondaryText)
            }
            .padding(.leading, 4)

            YomuTheme.cardBackground
                .asCard {
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(days, id: \.date) { day in
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(dayBarColor(for: day.date))
                                    .frame(
                                        height: max(4, CGFloat(day.pages) / CGFloat(maxPages) * 96)
                                    )
                                Text(Self.shortWeekday(for: day.date))
                                    .font(.caption2)
                                    .foregroundStyle(YomuTheme.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 120)
                    .padding(16)
                }
        }
    }

    func dayBarColor(for date: Date) -> Color {
        Calendar.current.isDateInToday(date) ? YomuTheme.accent : YomuTheme.accent.opacity(0.3)
    }

    var allTimeCard: some View {
        let stats = allTimeStats
        let (currentStreak, longestStreak) = streaks
        return VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("ALL_TIME"))
                .font(YomuTheme.sectionLabel())
                .foregroundStyle(YomuTheme.secondaryText)
                .padding(.leading, 4)

            YomuTheme.cardBackground
                .asCard {
                    VStack(spacing: 0) {
                        statRow(
                            label: NSLocalizedString("SERIES_PLURAL"),
                            value: "\(stats.seriesCount)"
                        )
                        Divider().padding(.leading, 16)
                        statRow(
                            label: NSLocalizedString("CHAPTER_PLURAL"),
                            value: "\(stats.chaptersRead)"
                        )
                        Divider().padding(.leading, 16)
                        statRow(
                            label: NSLocalizedString("PAGE_PLURAL"),
                            value: "\(stats.pagesRead)"
                        )
                        Divider().padding(.leading, 16)
                        statRow(
                            label: "阅读时长",
                            value: Self.formatDuration(stats.duration)
                        )
                        Divider().padding(.leading, 16)
                        statRow(
                            label: "连续阅读",
                            value: currentStreak > 0
                                ? "\(currentStreak) 天"
                                : "—"
                        )
                        Divider().padding(.leading, 16)
                        statRow(
                            label: "最长连续",
                            value: longestStreak > 0
                                ? "\(longestStreak) 天"
                                : "—"
                        )
                    }
                    .padding(.vertical, 4)
                }
        }
    }

    func statRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(YomuTheme.bodyText)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(YomuTheme.bodyText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar")
                .font(.system(size: 48))
                .foregroundStyle(YomuTheme.secondaryText)
            Text("暂无阅读统计")
                .font(.headline)
                .foregroundStyle(YomuTheme.bodyText)
            Text("开始阅读后，这里会显示你读过的漫画、章节、页数与阅读时长。")
                .font(.subheadline)
                .foregroundStyle(YomuTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    var clearCard: some View {
        VStack(spacing: 8) {
            YomuTheme.cardBackground
                .asCard {
                    Button {
                        showClearConfirm = true
                    } label: {
                        Text("清除阅读统计")
                            .fontWeight(.medium)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .disabled(isClearing || sessions?.isEmpty == true)
                }

            Text("仅清除阅读统计数据，不会删除阅读进度与历史记录。")
                .font(YomuTheme.footnote())
                .foregroundStyle(YomuTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
        }
    }

    // MARK: - 数据读写

    @MainActor
    func loadSessions() async {
        let snapshots = await CoreDataManager.shared.container.performBackgroundTask { context in
            CoreDataManager.shared.getSessions(context: context).compactMap { session -> SessionSnapshot? in
                guard
                    let startDate = session.startDate,
                    let endDate = session.endDate,
                    endDate > startDate,
                    let history = session.history
                else { return nil }
                return SessionSnapshot(
                    endDate: endDate,
                    pagesRead: Int(session.pagesRead),
                    duration: endDate.timeIntervalSince(startDate),
                    sourceId: history.sourceId,
                    mangaId: history.mangaId,
                    chapterId: history.chapterId,
                    totalPages: Int(history.total),
                    completed: history.completed
                )
            }
        }
        sessions = snapshots
    }

    @MainActor
    func clearStats() async {
        guard !isClearing else { return }
        isClearing = true
        defer { isClearing = false }
        await CoreDataManager.shared.container.performBackgroundTask { context in
            CoreDataManager.shared.clearSessions(context: context)
            try? context.save()
        }
        await loadSessions()
    }

    // MARK: - 纯函数（可单测的聚合逻辑）

    /// 聚合时段内的会话。interval 为 nil 时聚合全部会话。
    static func aggregate(sessions: [SessionSnapshot], in interval: DateInterval?) -> PeriodStats {
        let filtered: [SessionSnapshot]
        if let interval {
            filtered = sessions.filter { $0.endDate >= interval.start && $0.endDate < interval.end }
        } else {
            filtered = sessions
        }

        var result = PeriodStats()
        result.pagesRead = filtered.reduce(0) { $0 + $1.pagesRead }
        result.duration = filtered.reduce(0) { $0 + $1.duration }
        result.seriesCount = Set(filtered.map { "\($0.sourceId)\n\($0.mangaId)" }).count

        // 按章节汇总本时段内读过的页数；读完（页数 ≥ 总页数）或已标记完成才计入章节数。
        var pagesByChapter: [String: Int] = [:]
        var chapterInfo: [String: (totalPages: Int, completed: Bool)] = [:]
        for session in filtered {
            let key = "\(session.sourceId)\n\(session.mangaId)\n\(session.chapterId)"
            pagesByChapter[key, default: 0] += session.pagesRead
            chapterInfo[key] = (totalPages: session.totalPages, completed: session.completed)
        }
        result.chaptersRead = pagesByChapter.count { key, pages in
            let info = chapterInfo[key] ?? (totalPages: 0, completed: false)
            return info.completed || (info.totalPages > 0 && pages >= info.totalPages)
        }

        return result
    }

    /// 与 CoreDataManager.getStreakLengths 同规则的连续天数。
    static func streakLengths(days: Set<Date>) -> (current: Int, longest: Int) {
        let sortedDays = days.sorted()
        guard sortedDays.count >= 2 else { return (0, 0) }

        let calendar = Calendar.current
        var current = 1
        var longest = 1
        for i in 1..<sortedDays.count {
            let diff = calendar.dateComponents([.day], from: sortedDays[i - 1], to: sortedDays[i]).day ?? 0
            if diff == 1 {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }

        let today = calendar.startOfDay(for: Date())
        let lastDay = sortedDays.last!
        let diff = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
        let isCurrent = (diff == 0 || diff == 1) && longest >= 2

        return (
            current: isCurrent ? current : 0,
            longest: longest >= 2 ? longest : 0
        )
    }

    /// 时长格式化：不足 1 小时显示“X 分钟”，否则“X 小时 Y 分钟”（整小时省略分钟）。
    static func formatDuration(_ duration: TimeInterval) -> String {
        let totalMinutes = max(0, Int(duration / 60))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return "\(totalMinutes) 分钟"
        } else if minutes == 0 {
            return "\(hours) \(NSLocalizedString("HOUR_PLURAL"))"
        } else {
            return "\(hours) \(NSLocalizedString("HOUR_PLURAL")) \(minutes) 分钟"
        }
    }

    static func shortWeekday(for date: Date) -> String {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date) // 1 = 周日
        return calendar.shortWeekdaySymbols[weekday - 1]
    }
}

// MARK: - 卡片容器（Yomu 风格：白卡片、大圆角）

private extension Color {
    /// 把颜色包成 Yomu 卡片：圆角 26pt（YomuTheme.cardCornerRadius）。
    func asCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: YomuTheme.cardCornerRadius)
                    .fill(self)
            )
    }
}

#Preview {
    PlatformNavigationStack {
        ReadingStatsView(previewSessions: [
            .init(
                endDate: Date(),
                pagesRead: 42,
                duration: 32 * 60,
                sourceId: "zh.msxhm",
                mangaId: "1258",
                chapterId: "330",
                totalPages: 42,
                completed: true
            ),
            .init(
                endDate: Date(),
                pagesRead: 18,
                duration: 15 * 60,
                sourceId: "zh.msxhm",
                mangaId: "1258",
                chapterId: "329",
                totalPages: 40,
                completed: true
            ),
            .init(
                endDate: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
                pagesRead: 25,
                duration: 20 * 60,
                sourceId: "zh.msxhm",
                mangaId: "900",
                chapterId: "12",
                totalPages: 25,
                completed: true
            )
        ])
        .navigationBarTitleDisplayMode(.large)
    }
}
