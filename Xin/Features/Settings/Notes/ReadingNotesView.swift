//
//  ReadingNotesView.swift
//  Xin
//
//  阅读笔记列表。设置页“阅读笔记”行导航到这里。
//  空态文案取自 Yomu 准确规格：暂无阅读笔记。
//

import SwiftUI

struct ReadingNotesView: View {
    @StateObject private var store = NotesStore.shared

    @State private var noteToEdit: ReadingNote?
    @State private var noteToDelete: ReadingNote?
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if store.notes.isEmpty {
                UnavailableView(
                    NSLocalizedString("NO_READING_NOTES", value: "暂无阅读笔记", comment: "No Reading Notes"),
                    systemImage: "quote.bubble"
                )
            } else {
                List {
                    ForEach(store.notes) { note in
                        Button {
                            noteToEdit = note
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.mangaTitle)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("\(note.chapterTitle) · \(formattedDate(note.date))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Text(note.text)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                    .lineLimit(3)
                            }
                            .padding(.vertical, 4)
                        }
                        .swipeActions(edge: .trailing) {
                            Button {
                                noteToDelete = note
                                showDeleteConfirm = true
                            } label: {
                                Label(NSLocalizedString("DELETE"), systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                }
                .listStyle(.grouped)
                .scrollBackgroundHiddenPlease()
                .background(Color(uiColor: .systemGroupedBackground))
            }
        }
        .navigationTitle(NSLocalizedString("READING_NOTES", value: "阅读笔记", comment: "Reading Notes"))
        .sheet(item: $noteToEdit) { note in
            NoteEditorView(
                mangaId: note.mangaId,
                mangaTitle: note.mangaTitle,
                chapterId: note.chapterId,
                chapterTitle: note.chapterTitle,
                note: note
            )
        }
        .confirmationDialogOrAlert(
            NSLocalizedString("DELETE_THIS_NOTE", value: "删除这条笔记？", comment: "Delete this note?"),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(NSLocalizedString("DELETE"), role: .destructive) {
                if let noteToDelete {
                    store.delete(noteToDelete)
                }
            }
        } message: {
            if let noteToDelete {
                Text(noteToDelete.text)
            }
        }
    }

    private func formattedDate(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
