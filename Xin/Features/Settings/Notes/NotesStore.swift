//
//  NotesStore.swift
//  Xin
//
//  阅读笔记存储：Application Support/Notes/reading-notes.json。
//  不走 CoreData，纯 JSON 文件，方便备份与迁移。
//

import Foundation

struct ReadingNote: Identifiable, Codable, Equatable {
    var id: UUID
    var mangaId: String
    var mangaTitle: String
    var chapterId: String
    var chapterTitle: String
    var text: String
    var date: Date
}

final class NotesStore: ObservableObject {
    static let shared = NotesStore()

    @Published var notes: [ReadingNote] = []

    private static let directory = FileManager.default.applicationSupportDirectory
        .appendingPathComponent("Notes", isDirectory: true)
    private static let file = directory.appendingPathComponent("reading-notes.json")

    private init() {
        notes = Self.load()
    }

    // MARK: - Mutations

    func add(mangaId: String, mangaTitle: String, chapterId: String, chapterTitle: String, text: String) {
        let note = ReadingNote(
            id: UUID(),
            mangaId: mangaId,
            mangaTitle: mangaTitle,
            chapterId: chapterId,
            chapterTitle: chapterTitle,
            text: text,
            date: Date()
        )
        notes.insert(note, at: 0)
        save()
    }

    func update(_ note: ReadingNote, text: String) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[index].text = text
        notes[index].date = Date()
        // 最新改过的排在最前
        let updated = notes.remove(at: index)
        notes.insert(updated, at: 0)
        save()
    }

    func delete(_ note: ReadingNote) {
        notes.removeAll { $0.id == note.id }
        save()
    }

    // MARK: - Lookup

    /// 同一漫画同一章节已有的笔记（每章最多一条；编辑器保存时用它去重）。
    func note(mangaId: String, chapterId: String) -> ReadingNote? {
        notes.first { $0.mangaId == mangaId && $0.chapterId == chapterId }
    }

    // MARK: - Disk

    private static func load() -> [ReadingNote] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let loaded = try? decoder.decode([ReadingNote].self, from: data) else { return [] }
        // 最新在前
        return loaded.sorted { $0.date > $1.date }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(notes)
            try data.write(to: Self.file, options: .atomic)
        } catch {
            // 笔记丢了可重写，写失败只记日志，不弹框打断阅读
            print("NotesStore: failed to save notes: \(error)")
        }
    }
}
