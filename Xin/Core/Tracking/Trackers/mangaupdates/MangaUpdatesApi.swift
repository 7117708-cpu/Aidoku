//
//  MangaUpdatesApi.swift
//  Xin
//
//  Client for the MangaUpdates API (https://api.mangaupdates.com/v1).
//  Auth is a session token from PUT /account/login, sent as a Bearer token.
//  Endpoints and shapes follow Mihon's MangaUpdatesApi.

import Foundation

actor MangaUpdatesApi {
    let baseApiUrl = URL(string: "https://api.mangaupdates.com/v1")!

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }()

    private var token: String? {
        UserDefaults.standard.string(forKey: "Tracker.mangaupdates.token")
    }

    private func authorizedRequest(for url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func requestData(urlRequest: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let statusCode = (response as? HTTPURLResponse)?.statusCode else {
            return data
        }
        if statusCode == 401 {
            throw MangaUpdatesApiError.unauthorized
        }
        guard 200..<300 ~= statusCode else {
            throw MangaUpdatesApiError.httpError(statusCode: statusCode)
        }
        return data
    }

    private func object<T: Decodable>(from request: URLRequest) async throws -> T {
        try decoder.decode(T.self, from: try await requestData(urlRequest: request))
    }

    private func send<B: Encodable>(method: String, path: String, body: B) async throws {
        guard let url = URL(string: path, relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        var request = authorizedRequest(for: url)
        request.httpMethod = method
        request.httpBody = try encoder.encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        _ = try await requestData(urlRequest: request)
    }

    private func send(method: String, path: String) async throws {
        guard let url = URL(string: path, relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        var request = authorizedRequest(for: url)
        request.httpMethod = method
        _ = try await requestData(urlRequest: request)
    }
}

extension MangaUpdatesApi {
    /// Log in with a username and password. Returns a session token.
    func login(username: String, password: String) async throws -> MULoginResponse {
        guard let url = URL(string: "/account/login", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.httpBody = try encoder.encode(MULoginRequest(username: username, password: password))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await object(from: request)
    }

    /// Log out, invalidating the session token server-side. Best effort.
    func logout() async throws {
        try await send(method: "POST", path: "/account/logout")
    }

    /// Get the profile of the current user.
    func getCurrentUser() async throws -> MUCurrentUser {
        guard let url = URL(string: "/account/profile", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        return try await object(from: authorizedRequest(for: url))
    }

    /// Search series by title. Unauthenticated.
    func search(query: String) async throws -> MUSearchResult {
        guard let url = URL(string: "/series/search", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        var request = authorizedRequest(for: url)
        request.httpMethod = "POST"
        request.httpBody = try encoder.encode(MUSearchRequest(
            search: query,
            filterTypes: ["drama cd", "novel"]
        ))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await object(from: request)
    }

    /// Get series details by id. Returns nil for a 404.
    func getSeriesDetails(id: Int) async throws -> MURecord? {
        guard let url = URL(string: "/series/\(id)", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        do {
            return try await object(from: authorizedRequest(for: url))
        } catch MangaUpdatesApiError.httpError(let statusCode) where statusCode == 404 {
            return nil
        }
    }

    /// Get the user's list entry for a series. Throws (404) when not in a list.
    func getListItem(seriesId: Int) async throws -> MUListItem {
        guard let url = URL(string: "/lists/series/\(seriesId)", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        return try await object(from: authorizedRequest(for: url))
    }

    /// Get the user's rating for a series. Returns nil when unrated (404).
    func getRating(seriesId: Int) async throws -> MURating? {
        guard let url = URL(string: "/series/\(seriesId)/rating", relativeTo: baseApiUrl) else {
            throw MangaUpdatesApiError.invalidURL
        }
        do {
            return try await object(from: authorizedRequest(for: url))
        } catch MangaUpdatesApiError.httpError(let statusCode) where statusCode == 404 {
            return nil
        }
    }

    /// Add a series to a list.
    func addSeriesToList(seriesId: Int, listId: Int) async throws {
        let body = [MUListItemRequest(
            series: .init(id: seriesId),
            listId: listId,
            status: nil
        )]
        try await send(method: "POST", path: "/lists/series", body: body)
    }

    /// Update a series list entry (progress and/or list).
    func updateSeriesListItem(seriesId: Int, listId: Int, chapter: Int?, volume: Int?) async throws {
        let status: MUListItemRequest.MUStatusRequest?
        if chapter != nil || volume != nil {
            status = .init(chapter: chapter, volume: volume)
        } else {
            status = nil
        }
        let body = [MUListItemRequest(
            series: .init(id: seriesId),
            listId: listId,
            status: status
        )]
        try await send(method: "POST", path: "/lists/series/update", body: body)
    }

    /// Remove a series from all lists.
    func deleteSeriesFromList(seriesId: Int) async throws {
        try await send(method: "POST", path: "/lists/series/delete", body: [seriesId])
    }

    /// Set the rating for a series. A score of 0 removes the rating.
    func updateRating(seriesId: Int, score: Double) async throws {
        if score > 0 {
            try await send(method: "PUT", path: "/series/\(seriesId)/rating", body: MURatingRequest(rating: score))
        } else {
            try await send(method: "DELETE", path: "/series/\(seriesId)/rating")
        }
    }
}

enum MangaUpdatesApiError: Error {
    case invalidURL
    case unauthorized
    case httpError(statusCode: Int)
}
