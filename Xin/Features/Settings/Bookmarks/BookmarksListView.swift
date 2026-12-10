//
//  BookmarksListView.swift
//  Aidoku
//
//  Yomu-style bookmarks list (Xin v2 Stage 2).
//  Reached from the Settings "书签" row. Tapping a bookmark reopens the
//  reader at that chapter and page, reusing HistoryView's continue-reading
//  jump: manga from CoreData, chapters via MangaManager (fetched from the
//  source when needed), reader opened with ReaderViewController startPage.
//  Empty state copy is Yomu's own: "暂无书签" / "您收藏的页面将显示在此处。"
//  (strings-zh.json: "No bookmarks yet" / "Pages you bookmark will appear here.")
//

import AidokuRunner
import SwiftUI

struct BookmarksListView: View {
    @StateObject private var store = BookmarksStore.shared

    @EnvironmentObject private var path: NavigationCoordinator

    @State private var openingBookmarkId: UUID?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    var body: some View {
        Group {
            if store.bookmarks.isEmpty {
                UnavailableView(
                    "暂无书签",
                    systemImage: "bookmark",
                    description: Text("您收藏的页面将显示在此处。")
                )
            } else {
                List {
                    ForEach(store.bookmarks) { bookmark in
                        Button {
                            Task {
                                await openBookmark(bookmark)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bookmark.mangaTitle)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .foregroundStyle(.primary)
                                Text(subtitle(for: bookmark))
                                    .foregroundStyle(.secondary)
                                    .font(.subheadline)
                                    .lineLimit(1)
                            }
                        }
                        .tint(.primary)
                        .listRowBackground(YomuTheme.cardBackground)
                        .swipeActions(edge: .trailing) {
                            Button {
                                store.delete(bookmark)
                            } label: {
                                Label(NSLocalizedString("DELETE"), systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                }
                .listStyle(.grouped)
                .listSectionSpacingPlease(10)
                .scrollBackgroundHiddenPlease()
                .background(YomuTheme.groupedBackground)
            }
        }
        // 规格 §6：页标题是“书签”，“所有书签”是分组标题，不是页标题。
        .navigationTitle("书签")
        .navigationBarTitleDisplayMode(.automatic)
    }

    private func subtitle(for bookmark: Bookmark) -> String {
        var components: [String] = []
        if !bookmark.chapterTitle.isEmpty {
            components.append(bookmark.chapterTitle)
        }
        components.append(String(format: NSLocalizedString("PAGE_X"), bookmark.page))
        components.append(Self.dateFormatter.string(from: bookmark.date))
        return components.joined(separator: " - ")
    }

    /// Open the reader at the bookmarked chapter and page.
    /// Mirrors HistoryView.continueReading, but targets the bookmarked
    /// chapter instead of the next unread one, and passes the saved page
    /// as ReaderViewController's startPage so it opens exactly there
    /// (startPage beats the stored history resume position).
    @MainActor
    func openBookmark(_ bookmark: Bookmark) async {
        guard openingBookmarkId == nil else { return }
        openingBookmarkId = bookmark.id
        defer { openingBookmarkId = nil }

        guard let mangaId = BookmarksStore.parseMangaId(bookmark.mangaId) else { return }

        let manga = await CoreDataManager.shared.container.performBackgroundTask { context in
            CoreDataManager.shared.getManga(mangaId: mangaId, context: context)?.toNewManga()
        }

        // stored chapters, or fetched from the source when the manga is not in the library
        let (chapters, _) = await MangaManager.shared.getNextChapter(
            mangaId: mangaId,
            fallbackChapters: manga?.chapters,
            fetchIfNeeded: true
        )

        var targetManga = manga ?? AidokuRunner.Manga(
            sourceKey: mangaId.sourceKey,
            key: mangaId.mangaKey,
            title: bookmark.mangaTitle
        )
        if !chapters.isEmpty {
            targetManga.chapters = chapters
        }

        // the bookmarked chapter: prefer the fresh chapter list, fall back to the stored copy
        var chapter = chapters.first { $0.key == bookmark.chapterId }
        if chapter == nil {
            let chapterId = ChapterIdentifier(
                sourceKey: mangaId.sourceKey,
                mangaKey: mangaId.mangaKey,
                chapterKey: bookmark.chapterId
            )
            chapter = await CoreDataManager.shared.container.performBackgroundTask { context in
                CoreDataManager.shared.getChapter(chapterId: chapterId, context: context)?.toNewChapter()
            }
        }

        guard
            let rootViewController = path.rootViewController,
            rootViewController.view.window != nil
        else { return }

        guard let chapter else {
            // chapter is gone from the source and was never stored: open the manga page instead
            guard
                SourceManager.shared.store.isInstalled(sourceKey: mangaId.sourceKey)
                    || !targetManga.title.isEmpty
            else { return }
            path.push(MangaViewController(manga: targetManga, parent: rootViewController))
            return
        }

        guard let source = SourceManager.shared.store.source(for: mangaId.sourceKey) else {
            // source uninstalled: fall back to the manga page
            path.push(MangaViewController(manga: targetManga, parent: rootViewController))
            return
        }

        let readerController = ReaderViewController(
            source: source,
            manga: targetManga,
            chapter: chapter,
            startPage: bookmark.page
        )
        let navigationController = ReaderNavigationController(readerViewController: readerController)
        navigationController.modalPresentationStyle = .fullScreen
        path.present(navigationController)
    }
}
