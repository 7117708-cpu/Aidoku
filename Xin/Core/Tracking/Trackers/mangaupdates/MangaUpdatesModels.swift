//
//  MangaUpdatesModels.swift
//  Xin
//
//  Models for the MangaUpdates API (https://api.mangaupdates.com/v1).
//  Field shapes verified against Mihon's MangaUpdates DTOs and the official
//  OpenAPI spec (Belphemur/mangal). The API uses snake_case JSON throughout.

import Foundation

// MARK: - Auth

struct MULoginResponse: Decodable {
    let context: MUContext
}

struct MUContext: Decodable {
    let sessionToken: String
    let uid: Int
}

struct MUCurrentUser: Decodable {
    let username: String
}

struct MULoginRequest: Encodable {
    let username: String
    let password: String
}

// MARK: - Search

struct MUSearchResult: Decodable {
    let results: [MUSearchResultItem]
}

struct MUSearchResultItem: Decodable {
    let record: MURecord
}

struct MUSearchRequest: Encodable {
    let search: String
    let filterTypes: [String]
}

struct MURecord: Decodable {
    let seriesId: Int?
    let title: String?
    let url: String?
    let description: String?
    let image: MUImage?
    /// Series type, e.g. "Manga", "Manhwa", "Manhua", "Novel".
    let type: String?
}

struct MUImage: Decodable {
    let url: MUUrl?
}

struct MUUrl: Decodable {
    let original: String?
    let thumb: String?
}

// MARK: - Reading lists

struct MUListItem: Decodable {
    let series: MUSeries?
    let listId: Int?
    let status: MUStatus?
}

struct MUSeries: Decodable {
    let id: Int?
    let title: String?
}

struct MUStatus: Decodable {
    let volume: Int?
    let chapter: Int?
}

struct MURating: Decodable {
    let rating: Double?
}

struct MURatingRequest: Encodable {
    let rating: Double
}

/// Body for POST /lists/series and POST /lists/series/update.
/// Both endpoints take an array of items.
struct MUListItemRequest: Encodable {
    let series: MUSeriesReference
    let listId: Int
    let status: MUStatusRequest?

    struct MUSeriesReference: Encodable {
        let id: Int
    }

    struct MUStatusRequest: Encodable {
        let chapter: Int?
        let volume: Int?
    }
}
