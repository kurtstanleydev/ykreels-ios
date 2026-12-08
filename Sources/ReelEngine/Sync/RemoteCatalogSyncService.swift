import Foundation
import ReelCore
import ReelDatabase

/// Result outcome of a remote catalog sync operation.
public enum CatalogSyncResult: Sendable, Equatable {
    case updated(dramasCount: Int, episodesCount: Int)
    case notModified
    case failed(reason: String)
}

/// Service that automatically queries and updates drama series from a remote CDN/feed.
/// Features HTTP conditional requests (ETag / 304 Not Modified), stale-series pruning,
/// persisted sync preferences, and graceful offline fallback.
public actor RemoteCatalogSyncService {
    public static let shared = RemoteCatalogSyncService()

    public static let defaultFeedURL = URL(
        string: "https://raw.githubusercontent.com/kurtapexlegends-bot/ykreels-ios/main/catalog.json"
    )!

    private let userDefaultsKeyETag = "ykreels.catalog.etag"
    private let userDefaultsKeyLastModified = "ykreels.catalog.last_modified"
    private let userDefaultsKeyCustomURL = "ykreels.catalog.custom_url"
    private let userDefaultsKeyLastSyncedAt = "ykreels.catalog.last_synced_at"
    private let userDefaultsKeyAutoSyncEnabled = "ykreels.catalog.auto_sync_enabled"

    private var lastSyncAttempt: Date = .distantPast
    private let minimumSyncInterval: TimeInterval = 30.0

    private init() {}

    /// The active remote feed URL (custom URL if set, otherwise default GitHub Raw CDN).
    public var activeFeedURL: URL {
        if let custom = UserDefaults.standard.string(forKey: userDefaultsKeyCustomURL),
           let url = URL(string: custom), !custom.isEmpty {
            return url
        }
        return Self.defaultFeedURL
    }

    /// Returns the timestamp of the last successful catalog sync check, if any.
    public func getLastSyncedAt() -> Date? {
        UserDefaults.standard.object(forKey: userDefaultsKeyLastSyncedAt) as? Date
    }

    /// Returns whether automatic background/launch catalog syncing is enabled (defaults to true).
    public func isAutoSyncEnabled() -> Bool {
        guard UserDefaults.standard.object(forKey: userDefaultsKeyAutoSyncEnabled) != nil else {
            return true
        }
        return UserDefaults.standard.bool(forKey: userDefaultsKeyAutoSyncEnabled)
    }

    /// Persists the user's automatic catalog sync preference.
    public func setAutoSyncEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: userDefaultsKeyAutoSyncEnabled)
    }

    /// Sets or clears a custom remote catalog feed URL.
    public func setCustomFeedURL(_ urlString: String?) {
        if let urlString = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !urlString.isEmpty {
            UserDefaults.standard.set(urlString, forKey: userDefaultsKeyCustomURL)
        } else {
            UserDefaults.standard.removeObject(forKey: userDefaultsKeyCustomURL)
        }
        UserDefaults.standard.removeObject(forKey: userDefaultsKeyETag)
        UserDefaults.standard.removeObject(forKey: userDefaultsKeyLastModified)
    }

    /// Triggers an automatic sync on launch or foreground when auto-sync is enabled.
    @discardableResult
    public func syncOnLaunchIfEnabled() async -> CatalogSyncResult {
        await syncCatalog(force: false)
    }

    /// Synchronizes catalog with remote endpoint if enabled and throttle window has passed, or when forced.
    @discardableResult
    public func syncCatalog(force: Bool = false) async -> CatalogSyncResult {
        let now = Date()
        if !force {
            guard isAutoSyncEnabled() else { return .notModified }
            guard now.timeIntervalSince(lastSyncAttempt) >= minimumSyncInterval else { return .notModified }
        }
        lastSyncAttempt = now

        let request = makeFeedRequest(force: force)
        do {
            let session = URLSession(configuration: .ephemeral)
            let (data, response) = try await session.data(for: request)
            return try await handleResponse(data: data, response: response)
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    private func makeFeedRequest(force: Bool) -> URLRequest {
        var request = URLRequest(url: activeFeedURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 12.0
        request.cachePolicy = .reloadIgnoringLocalCacheData

        guard !force else { return request }
        if let etag = UserDefaults.standard.string(forKey: userDefaultsKeyETag) {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        if let lastMod = UserDefaults.standard.string(forKey: userDefaultsKeyLastModified) {
            request.setValue(lastMod, forHTTPHeaderField: "If-Modified-Since")
        }
        return request
    }

    private func handleResponse(data: Data, response: URLResponse) async throws -> CatalogSyncResult {
        guard let httpResponse = response as? HTTPURLResponse else {
            return .failed(reason: "Invalid server response")
        }
        if httpResponse.statusCode == 304 {
            UserDefaults.standard.set(Date(), forKey: userDefaultsKeyLastSyncedAt)
            return .notModified
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            return .failed(reason: "HTTP Error \(httpResponse.statusCode)")
        }
        return try processPayload(data: data, httpResponse: httpResponse)
    }

    private func processPayload(data: Data, httpResponse: HTTPURLResponse) throws -> CatalogSyncResult {
        let payload = try decodePayload(from: data)
        guard !payload.items.isEmpty else {
            return .failed(reason: "Remote catalog returned no dramas")
        }

        try DramaRepository.shared.replaceCatalogItems(payload.items)
        persistSyncHeaders(from: httpResponse)

        let totalEpisodes = payload.items.reduce(0) { $0 + $1.episodes.count }
        return .updated(dramasCount: payload.items.count, episodesCount: totalEpisodes)
    }

    private func decodePayload(from data: Data) throws -> RemoteCatalogPayload {
        let isoDecoder = JSONDecoder()
        isoDecoder.dateDecodingStrategy = .iso8601
        if let decoded = try? isoDecoder.decode(RemoteCatalogPayload.self, from: data) {
            return decoded
        }
        return try JSONDecoder().decode(RemoteCatalogPayload.self, from: data)
    }

    private func persistSyncHeaders(from httpResponse: HTTPURLResponse) {
        if let etag = httpResponse.allHeaderFields["Etag"] as? String ?? httpResponse.allHeaderFields["ETag"] as? String {
            UserDefaults.standard.set(etag, forKey: userDefaultsKeyETag)
        }
        if let lastMod = httpResponse.allHeaderFields["Last-Modified"] as? String {
            UserDefaults.standard.set(lastMod, forKey: userDefaultsKeyLastModified)
        }
        UserDefaults.standard.set(Date(), forKey: userDefaultsKeyLastSyncedAt)
    }
}
