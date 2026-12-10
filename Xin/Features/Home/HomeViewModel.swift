//
//  HomeViewModel.swift
//  Xin
//
//  首页“继续阅读”的数据：复用阅读历史（与 HistoryView 同一 CoreData 来源），
//  只取最近一条记录。漫画 / 章节先读 CoreData，缺失时走图源补取，
//  与 HistoryView 的补取逻辑一致。
//

import AidokuRunner
import Combine
import SwiftUI

extension HomeView {
    @MainActor
    class ViewModel: ObservableObject {
        struct ContinueReadingItem {
            let mangaId: MangaIdentifier
            let manga: AidokuRunner.Manga
            let chapter: AidokuRunner.Chapter?
            let source: AidokuRunner.Source?
            /// 0...1；已读完且无下一话时为 1
            let progress: Double
        }

        @Published var item: ContinueReadingItem?
        @Published var isLoading = true

        private var cancellables = Set<AnyCancellable>()
        private var loadTask: Task<Void, Never>?

        init() {
            // 阅读历史变化时刷新首页（与 HistoryView.ViewModel 监听的同一组通知，
            // 另加历史锁定设置：锁定期间首页不泄露最近读过的漫画）
            for name in [
                Notification.Name.updateHistory,
                .historyAdded,
                .historyRemoved,
                .historySet,
                .historyLockTabSetting
            ] {
                NotificationCenter.default.publisher(for: name)
                    .sink { [weak self] _ in
                        Task { @MainActor in
                            await self?.load()
                        }
                    }
                    .store(in: &cancellables)
            }
        }

        func load() async {
            loadTask?.cancel()
            loadTask = Task { await loadLatest() }
            await loadTask?.value
        }

        private func loadLatest() async {
            // 历史被锁定时不显示最近读过的漫画（与 HistoryView 的锁定行为一致）
            guard !UserDefaults.standard.bool(forKey: "History.lockHistoryTab") else {
                item = nil
                isLoading = false
                return
            }

            // 1. 最近一条历史记录
            let recent = await CoreDataManager.shared.container.performBackgroundTask { context in
                CoreDataManager.shared.getRecentHistory(limit: 1, offset: 0, context: context).first
            }
            guard let recent, !Task.isCancelled else {
                item = nil
                isLoading = false
                return
            }
            let chapterId = recent.identifier
            let mangaId = chapterId.mangaIdentifier
            let completed = recent.completed
            let progress: Double = {
                if completed { return 1 }
                guard recent.total > 0, recent.progress > 0 else { return 0 }
                return min(1, Double(recent.progress) / Double(recent.total))
            }()

            // 2. 漫画 + 章节（CoreData 优先，缺失时走图源补取）
            var (manga, chapter) = await CoreDataManager.shared.container.performBackgroundTask { context in
                (
                    CoreDataManager.shared.getManga(mangaId: mangaId, context: context)?.toNewManga(),
                    CoreDataManager.shared.getChapter(chapterId: chapterId, context: context)?.toNewChapter()
                )
            }
            let source = await SourceManager.shared.source(for: mangaId.sourceKey)
            if manga == nil || chapter == nil, let source {
                let tempManga = AidokuRunner.Manga(sourceKey: mangaId.sourceKey, key: mangaId.mangaKey, title: "")
                if let updated = try? await source.getMangaUpdate(
                    manga: tempManga,
                    needsDetails: manga == nil,
                    needsChapters: true
                ) {
                    if manga == nil { manga = updated }
                    if chapter == nil {
                        chapter = updated.chapters?.first { $0.key == chapterId.chapterKey }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            guard let manga else {
                // 连漫画都取不到：卡片没有标题 / 封面可显示，按空态处理
                item = nil
                isLoading = false
                return
            }

            // 3. 上一话已读完时，卡片显示下一话（与 HistoryView.continueReading 的选话逻辑一致）
            var displayChapter = chapter
            var displayProgress = progress
            if completed {
                let (_, nextChapter) = await MangaManager.shared.getNextChapter(
                    mangaId: mangaId,
                    fallbackChapters: manga.chapters,
                    fetchIfNeeded: true
                )
                if let nextChapter {
                    displayChapter = nextChapter
                    displayProgress = 0
                }
            }

            item = ContinueReadingItem(
                mangaId: mangaId,
                manga: manga,
                chapter: displayChapter,
                source: source,
                progress: displayProgress
            )
            isLoading = false
        }
    }
}
