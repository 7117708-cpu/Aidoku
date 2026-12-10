//
//  DailyGoalStore.swift
//  Xin
//
//  每日目标（设置 → 每日目标行）。Yomu 设置页“每日目标”行的目标值与当日进度：
//  - 目标值：每天要读的页数，0 = 关闭；步进 5，范围 0...500，存在 UserDefaults。
//  - 当日进度：阅读会话（ReadingSessionObject）里 endDate 落在今天的 pagesRead 之和。
//    只有“会话记录功能上线后、非隐身模式下、有实际翻页”的阅读才有会话，
//    更早的阅读历史与隐身阅读不计入（与阅读统计页同口径）。
//

import Combine
import CoreData
import Foundation

@MainActor
final class DailyGoalStore: ObservableObject {
    static let step = 5
    static let maxGoal = 500

    private static let goalKey = SettingsKey<Int>("DailyGoal.pages", default: 0)

    @Published private(set) var goal: Int
    @Published private(set) var todayPages: Int = 0

    init() {
        self.goal = Self.goalKey.get()
    }

    var isOff: Bool {
        goal <= 0
    }

    /// 行右侧显示的值：关闭时“关闭”，否则“今日已读/目标 页”。
    var valueText: String {
        if isOff {
            return "关闭"
        }
        return "\(todayPages)/\(goal) 页"
    }

    func increase() {
        setGoal(min(Self.maxGoal, goal + Self.step))
    }

    func decrease() {
        setGoal(max(0, goal - Self.step))
    }

    private func setGoal(_ newValue: Int) {
        guard newValue != goal else { return }
        goal = newValue
        Self.goalKey.set(newValue)
    }

    func refreshTodayPages() async {
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let pages = await CoreDataManager.shared.container.performBackgroundTask { context in
            let request = NSFetchRequest<NSDictionary>(entityName: "ReadingSession")
            request.resultType = .dictionaryResultType
            request.propertiesToFetch = ["pagesRead"]
            request.predicate = NSPredicate(format: "endDate >= %@", startOfDay as NSDate)
            let results = (try? context.fetch(request)) ?? []
            return results.compactMap { $0["pagesRead"] as? Int }.reduce(0, +)
        }
        todayPages = pages
    }
}
