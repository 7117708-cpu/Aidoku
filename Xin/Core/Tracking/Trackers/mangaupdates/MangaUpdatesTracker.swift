//
//  MangaUpdatesTracker.swift
//  Xin
//
//  MangaUpdates tracker for Xin.
//  Username/password login (no OAuth app registration): the password is sent
//  directly to MangaUpdates and never stored, only the session token is kept.
//  List ids: reading 0, wish 1, complete 2, unfinished 3, hold 4.

import AidokuRunner
import Foundation

/// MangaUpdates tracker.
final class MangaUpdatesTracker: CredentialsTracker {
    let id = "mangaupdates"
    let name = "MangaUpdates"
    let icon = PlatformImage(named: "mangaupdates")

    let api = MangaUpdatesApi()

    func getTrackerInfo() -> TrackerInfo {
        .init(supportedStatuses: TrackStatus.defaultStatuses, scoreType: .tenPointDecimal)
    }

    func login(username: String, password: String) async throws {
        let response = try await api.login(username: username, password: password)
        token = response.context.sessionToken
        needsRelogin = false
        // verify the session and keep the canonical username
        let user = try await api.getCurrentUser()
        self.username = user.username
    }

    func logout() async throws {
        try? await api.logout()
        token = nil
        username = nil
        needsRelogin = false
    }

    func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        guard let seriesId = Int(trackId) else {
            throw MangaUpdatesTrackerError.invalidId
        }
        // already in a list: nothing to add (a 404 means it is not in a list yet)
        if (try? await withAuthCheck({ try await self.api.getListItem(seriesId: seriesId) })) != nil {
            return nil
        }
        try await withAuthCheck({
            try await self.api.addSeriesToList(
                seriesId: seriesId,
                listId: highestChapterRead != nil ? 0 : 1
            )
        })
        return nil
    }

    func update(trackId: String, update: TrackUpdate) async throws {
        guard let seriesId = Int(trackId) else {
            throw MangaUpdatesTrackerError.invalidId
        }
        // the update needs a list id; fetch the current state when unchanged
        let status: TrackStatus
        if let updateStatus = update.status {
            status = updateStatus
        } else {
            status = try await getState(trackId: trackId).status ?? .reading
        }
        try await withAuthCheck({
            try await self.api.updateSeriesListItem(
                seriesId: seriesId,
                listId: Self.muListId(for: status),
                chapter: update.lastReadChapter.flatMap { Int(floor($0)) },
                volume: update.lastReadVolume
            )
        })
        // tenPointDecimal stores tenths as an integer (85 = 8.5); 0 removes the rating
        if let score = update.score {
            try await withAuthCheck({
                try await self.api.updateRating(seriesId: seriesId, score: score > 0 ? Double(score) / 10.0 : 0)
            })
        }
    }

    func getState(trackId: String) async throws -> TrackState {
        guard let seriesId = Int(trackId) else {
            throw MangaUpdatesTrackerError.invalidId
        }
        let item = try await withAuthCheck({ try await self.api.getListItem(seriesId: seriesId) })
        let rating = try? await api.getRating(seriesId: seriesId)
        return TrackState(
            score: rating?.rating.map { Int(($0 * 10).rounded()) },
            status: item.listId.map(Self.trackStatus(for:)),
            // wish list entries have no progress
            lastReadChapter: item.listId == 1 ? 0 : item.status?.chapter.flatMap(Float.init),
            lastReadVolume: item.status?.volume,
            // MangaUpdates exposes no reliable total; Mihon reports 0 as well
            totalChapters: nil,
            totalVolumes: nil,
            startReadDate: nil,
            finishReadDate: nil
        )
    }

    func getUrl(trackId: String) -> URL? {
        URL(string: "https://www.mangaupdates.com/series.html?id=\(trackId)")
    }

    func search(for manga: AidokuRunner.Manga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        let records: [MURecord]
        if title.hasPrefix("id:") {
            // search by MangaUpdates series id (Mihon parity)
            let idString = title.dropFirst(3).trimmingCharacters(in: .whitespaces)
            if let seriesId = Int(idString), let record = try? await api.getSeriesDetails(id: seriesId) {
                records = [record]
            } else {
                records = []
            }
        } else {
            records = try await api.search(query: title).results.map { $0.record }
        }
        return records.compactMap { record in
            guard let seriesId = record.seriesId else { return nil }
            return TrackSearchItem(
                id: String(seriesId),
                title: record.title,
                coverUrl: record.image?.url?.original,
                description: record.description,
                status: nil,
                type: record.type.map(Self.mediaType(for:)),
                tracked: false
            )
        }
    }

    // MARK: - Status mapping

    /// Aidoku status -> MangaUpdates list id.
    static func muListId(for status: TrackStatus) -> Int {
        switch status {
            case .reading, .rereading: 0
            case .planning: 1
            case .completed: 2
            case .dropped: 3
            case .paused: 4
            default: 0
        }
    }

    /// MangaUpdates list id -> Aidoku status.
    static func trackStatus(for listId: Int) -> TrackStatus {
        switch listId {
            case 0: .reading
            case 1: .planning
            case 2: .completed
            case 3: .dropped
            case 4: .paused
            default: .reading
        }
    }

    static func mediaType(for type: String) -> MediaType {
        switch type.lowercased() {
            case "manga": .manga
            case "manhwa": .manhwa
            case "manhua": .manhua
            case "novel": .novel
            default: .unknown
        }
    }

    /// Runs an authenticated API call, flagging the tracker for relogin on a 401.
    private func withAuthCheck<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch MangaUpdatesApiError.unauthorized {
            needsRelogin = true
            throw MangaUpdatesApiError.unauthorized
        }
    }
}

enum MangaUpdatesTrackerError: Error {
    case invalidId
}
