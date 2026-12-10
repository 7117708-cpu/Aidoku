//
//  NoteEditorView.swift
//  Xin
//
//  写笔记的编辑器，新建和编辑共用。阅读器菜单“为本章添加笔记”
//  和阅读笔记列表的点按编辑都进这里。
//

import SwiftUI

struct NoteEditorView: View {
    let mangaId: String
    let mangaTitle: String
    let chapterId: String
    let chapterTitle: String
    let note: ReadingNote?

    @State private var text: String
    @StateObject private var store = NotesStore.shared

    @Environment(\.dismiss) private var dismiss

    init(mangaId: String, mangaTitle: String, chapterId: String, chapterTitle: String, note: ReadingNote? = nil) {
        self.mangaId = mangaId
        self.mangaTitle = mangaTitle
        self.chapterId = chapterId
        self.chapterTitle = chapterTitle
        self.note = note
        self._text = State(initialValue: note?.text ?? "")
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        PlatformNavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                // 本章归属
                VStack(alignment: .leading, spacing: 2) {
                    Text(mangaTitle)
                        .font(.headline)
                        .lineLimit(1)
                    Text(chapterTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(NSLocalizedString("NOTE_EDITOR_PLACEHOLDER", value: "写下你对这一章的想法…", comment: "Write down your thoughts on this chapter…"))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $text)
                        .scrollBackgroundHiddenPlease()
                        .padding(.horizontal, 16)
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(
                note == nil
                    ? NSLocalizedString("ADD_NOTE_FOR_THIS_CHAPTER", value: "为本章添加笔记", comment: "Add Note for This Chapter")
                    : NSLocalizedString("EDIT_NOTE", value: "编辑笔记", comment: "Edit Note")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("CANCEL")) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("SAVE")) {
                        save()
                    }
                    .disabled(trimmedText.isEmpty)
                }
            }
        }
    }

    private func save() {
        let text = trimmedText
        guard !text.isEmpty else { return }

        if let note {
            store.update(note, text: text)
        } else if let existing = store.note(mangaId: mangaId, chapterId: chapterId) {
            // 同一章节已有笔记就地改，不产生重复条目
            store.update(existing, text: text)
        } else {
            store.add(
                mangaId: mangaId,
                mangaTitle: mangaTitle,
                chapterId: chapterId,
                chapterTitle: chapterTitle,
                text: text
            )
        }
        dismiss()
    }
}
