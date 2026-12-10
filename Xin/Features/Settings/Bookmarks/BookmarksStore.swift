//
//  BookmarksStore.swift
//  Aidoku
//
//  Yomu-style bookmarks (Xin v2 Stage 2).
//  A bookmark is one saved reading position: manga + chapter + page.
//  Stored as JSON in Application Support — the CoreData model is untouched.
//  The reader menu calls `save(...)` (see `mangaId(for:)` for the id format);
//  the settings list reads `bookmarks` and opens entries via
//  `BookmarksListView`.
//

import Foundation

/// One saved reading position.
struct Bookmark: Identifiable, Codable {
    var id: UUID
    var mangaId: String
    var mangaTitle: String
    var chapterId: String
    var chapterTitle: String
    var page: Int
    var date: Date
}

@MainActor
final class BookmarksStore: ObservableObject {
    static let shared = BookmarksStore()

    @Published var bookmarks: [Bookmark] = []

    private static var directoryURL: URL {
        FileManager.default.applicationSupportDirectory
            .appendingPathComponent("Bookmarks", isDirectory: true)
    }

    /// Application Support/Bookmarks/bookmarks.json
    private static var fileURL: URL {
        directoryURL.appendingPathComponent("bookmarks.json")
    }

    private init() {
        bookmarks = Self.load().sorted { $0.date > $1.date }
    }

    /// Save a reading position. `page` is 1-based, matching
    /// `ReaderViewController`'s page numbering. Saving the same
    /// manga + chapter again moves the existing bookmark to the new
    /// page instead of creating a duplicate.
    func save(mangaId: String, mangaTitle: String, chapterId: String, chapterTitle: String, page: Int) {
        let page = max(1, page)
        if let index = bookmarks.firstIndex(where: { $0.mangaId == mangaId && $0.chapterId == chapterId }) {
            bookmarks[index].page = page
            bookmarks[index].date = Date()
            bookmarks[index].mangaTitle = mangaTitle
            bookmarks[index].chapterTitle = chapterTitle
        } else {
            bookmarks.append(
                Bookmark(
                    id: UUID(),
                    mangaId: mangaId,
                    mangaTitle: mangaTitle,
                    chapterId: chapterId,
                    chapterTitle: chapterTitle,
                    page: page,
                    date: Date()
                )
            )
        }
        bookmarks.sort { $0.date > $1.date }
        persist()
    }

    func delete(_ bookmark: Bookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        persist()
    }

    /// Canonical `mangaId` string for a manga. The reader menu should pass
    /// `BookmarksStore.mangaId(for: manga.identifier)` (or the equivalent
    /// `"\(sourceKey)\u{1F}\(mangaKey)"`) so the id round-trips exactly.
    /// The unit separator is used because source keys contain dots, so
    /// `MangaIdentifier.description` (`sourceKey.mangaKey`) cannot be
    /// split back reliably.
    static func mangaId(for mangaId: MangaIdentifier) -> String {
        "\(mangaId.sourceKey)\u{1F}\(mangaId.mangaKey)"
    }

    /// Split a stored `mangaId` back into source + manga keys.
    /// Accepts the canonical unit-separator format, and — for robustness —
    /// `MangaIdentifier.description` (`sourceKey.mangaKey`): the source key
    /// is matched against the installed sources (longest match wins),
    /// falling back to splitting on the first `.` otherwise.
    static func parseMangaId(_ mangaId: String) -> MangaIdentifier? {
        if let separator = mangaId.firstIndex(of: "\u{1F}") {
            let sourceKey = String(mangaId[..<separator])
            let mangaKey = String(mangaId[mangaId.index(after: separator)...])
            guard !sourceKey.isEmpty, !mangaKey.isEmpty else { return nil }
            return MangaIdentifier(sourceKey: sourceKey, mangaKey: mangaKey)
        }
        let installedKeys = SourceStore.shared.sourcesByKey.keys.sorted { $0.count > $1.count }
        for sourceKey in installedKeys where mangaId.hasPrefix(sourceKey + ".") {
            let mangaKey = String(mangaId.dropFirst(sourceKey.count + 1))
            guard !mangaKey.isEmpty else { return nil }
            return MangaIdentifier(sourceKey: sourceKey, mangaKey: mangaKey)
        }
        guard let dot = mangaId.firstIndex(of: ".") else { return nil }
        let sourceKey = String(mangaId[..<dot])
        let mangaKey = String(mangaId[mangaId.index(after: dot)...])
        guard !sourceKey.isEmpty, !mangaKey.isEmpty else { return nil }
        return MangaIdentifier(sourceKey: sourceKey, mangaKey: mangaKey)
    }

    private static func load() -> [Bookmark] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([Bookmark].self, from: data)) ?? []
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: Self.directoryURL, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(bookmarks)
            try data.write(to: Self.fileURL, options: .atomic)
        } catch {
            LogManager.logger.error("BookmarksStore: failed to save bookmarks: \(error.localizedDescription)")
        }
    }
}
