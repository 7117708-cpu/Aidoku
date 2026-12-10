//
//  HomeView.swift
//  Xin
//
//  Yomu 首页 tab：大标题“首页”，右上角圆形搜索按钮，
//  下方一张“继续阅读”大圆角白卡片（封面 + 红字 + 标题 + 章节行 + 进度条 + 红色开始阅读药丸按钮）。
//  无阅读记录时显示 Yomu 风格空态（居中灰图标 + 粗体标题 + 灰副文案）。
//
//  截图对照（~/workspace/user/files/，Yomu 首页 640329E1-...jpg）：
//  - 浅底 #F2F2F7（YomuTheme.groupedBackground），白卡片大圆角 24pt
//  - 右上角白底圆形搜索钮（48pt，细灰边，黑放大镜）
//  - 卡片内：红字“继续阅读”13pt 加粗、标题 20pt 加粗、
//    章节行 15pt 灰字、细进度条（灰轨 #E8E8ED + 红填充，高 4pt）、红色药丸按钮（高 44pt）
//

import AidokuRunner
import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = ViewModel()

    @State private var openingReader = false

    @EnvironmentObject private var path: NavigationCoordinator

    /// 点右上角搜索圆钮：由 TabBarController 接管，打开全局搜索。
    var onSearchTap: (() -> Void)? = nil

    /// 进度条轨道色：浅色 #E8E8ED，深色 #2C2C2E（与选中药丸底深色值同档；规格只给了浅色值）。
    private static let progressTrackColor = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1.000)
            : UIColor(red: 0.910, green: 0.910, blue: 0.929, alpha: 1.000)
    })

    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let item = viewModel.item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        continueReadingCard(item: item)
                    }
                    .padding(.horizontal, YomuTheme.cardMargin)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
                }
                .scrollBackgroundHiddenPlease()
            } else {
                UnavailableView(
                    NSLocalizedString("NO_HISTORY"),
                    systemImage: "book.fill",
                    description: Text(NSLocalizedString("NO_HISTORY_TEXT"))
                )
                .ignoresSafeArea()
            }
        }
        .background(YomuTheme.groupedBackground)
        // Yomu 首页标题；zh-Hans 表里的 HOME = “主页”，与 Yomu 不一致，故用字面量
        .navigationTitle("首页")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    onSearchTap?()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(YomuTheme.cardBackground))
                        .overlay(Circle().stroke(YomuTheme.pillBorder, lineWidth: 1))
                }
                .accessibilityLabel(Text(NSLocalizedString("SEARCH")))
            }
        }
        .task {
            await viewModel.load()
        }
    }

    func continueReadingCard(item: ViewModel.ContinueReadingItem) -> some View {
        Button {
            Task {
                await continueReading(item: item)
            }
        } label: {
            HStack(alignment: .top, spacing: 16) {
                MangaCoverView(
                    source: item.source,
                    coverImage: item.manga.cover ?? "",
                    width: 110,
                    height: 148,
                    downsampleWidth: 110
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 6) {
                    Text(NSLocalizedString("CONTINUE_READING"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(YomuTheme.accent)

                    Text(item.manga.title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(YomuTheme.bodyText)
                        .lineLimit(1)

                    if let chapterLine = makeChapterLine(chapter: item.chapter) {
                        Text(chapterLine)
                            .font(YomuTheme.body())
                            .foregroundStyle(YomuTheme.secondaryText)
                            .lineLimit(1)
                    }

                    // 进度条：灰轨 #E8E8ED（深色 #2C2C2E）+ 红填充，高 4pt
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Self.progressTrackColor)
                            Capsule()
                                .fill(YomuTheme.accent)
                                .frame(width: max(0, geometry.size.width * item.progress))
                        }
                    }
                    .frame(height: 4)
                    .padding(.top, 6)

                    // 红色药丸按钮（与整张卡片同一动作：继续读那一话），高 44pt、胶囊圆角 22pt
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(NSLocalizedString("START_READING"))
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(height: 44)
                    .padding(.horizontal, 18)
                    .background(Capsule().fill(YomuTheme.accent))
                    .padding(.top, 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(YomuTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: YomuTheme.cardCornerRadius))
        }
        .buttonStyle(.plain)
    }

    /// 章节行，Yomu 格式如 “Ch.1 - 第 1 話-門縫傳出呻吟聲”。
    func makeChapterLine(chapter: AidokuRunner.Chapter?) -> String? {
        guard let chapter else { return nil }
        var parts: [String] = []
        if let chapterNum = chapter.chapterNumber, chapterNum >= 0 {
            parts.append(String(format: "Ch.%g", chapterNum))
        }
        if let title = chapter.title, !title.isEmpty {
            parts.append(title)
        }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " - ")
    }

    // 打开最近读的漫画，从断点处继续读；与 HistoryView.continueReading 同一流程
    func continueReading(item: ViewModel.ContinueReadingItem) async {
        guard !openingReader else { return }
        openingReader = true
        defer { openingReader = false }

        let mangaId = item.mangaId
        var manga = item.manga

        let (chapters, nextChapter) = await MangaManager.shared.getNextChapter(
            mangaId: mangaId,
            fallbackChapters: manga.chapters,
            fetchIfNeeded: true
        )
        if !chapters.isEmpty {
            manga.chapters = chapters
        }

        // 用户可能在章节加载期间切走，切走后不再打开阅读器
        guard
            let rootViewController = path.rootViewController,
            rootViewController.view.window != nil,
            rootViewController.navigationController?.topViewController === rootViewController
        else { return }

        guard
            let chapter = nextChapter,
            let source = SourceManager.shared.store.source(for: mangaId.sourceKey)
        else {
            // 没东西可读（或图源缺失），改为打开漫画页
            guard
                SourceManager.shared.store.isInstalled(sourceKey: mangaId.sourceKey) || !manga.title.isEmpty
            else {
                return
            }
            path.push(MangaViewController(manga: manga, parent: rootViewController))
            return
        }

        let readerController = ReaderViewController(
            source: source,
            manga: manga,
            chapter: chapter
        )
        let navigationController = ReaderNavigationController(readerViewController: readerController)
        navigationController.modalPresentationStyle = .fullScreen
        path.present(navigationController)
    }
}
