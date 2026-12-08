import Foundation
import GRDB
import ReelCore

extension Notification.Name {
    /// Notification posted whenever dramas, episodes, or bookmarks change in SQLite.
    public static let dramaCatalogDidUpdate = Notification.Name("ReelDramaCatalogDidUpdate")
}

extension DramaRepository {
    public static let seedVersionDefaultsKey = "ykreels.catalog.seed_version"
    public static let currentCatalogSeedVersion = 4

    /// Atomically upserts dramas and episodes in one SQLite transaction.
    /// When `pruneRemoved` is true, deletes stale dramas and episodes not in `items`
    /// while preserving user `isBookmarked` flags, download states, and valid `playback_progress`.
    public func upsertCatalogItems(_ items: [DramaCatalogItem], pruneRemoved: Bool = false) throws {
        guard !items.isEmpty else { return }

        try database.writer.write { db in
            if pruneRemoved {
                let incomingDramaIds = items.map(\.drama.id)
                let placeholders = Array(repeating: "?", count: incomingDramaIds.count).joined(separator: ", ")
                try db.execute(
                    sql: "DELETE FROM dramas WHERE id NOT IN (\(placeholders))",
                    arguments: StatementArguments(incomingDramaIds)
                )
            }

            for item in items {
                try self.executeUpsertDrama(db, drama: item.drama, preserveBookmark: true)
                if pruneRemoved {
                    try self.pruneStaleEpisodes(db, dramaId: item.drama.id, validEpisodes: item.episodes)
                }
                for episode in item.episodes {
                    try self.executeUpsertEpisode(db, episode: episode, preserveDownloadState: true)
                }
            }
        }

        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .dramaCatalogDidUpdate, object: nil)
        }
    }

    /// Atomically replaces the local catalog with `items`, pruning any obsolete series or episodes
    /// while preserving user bookmarks and valid watch progress on surviving series.
    public func replaceCatalogItems(_ items: [DramaCatalogItem]) throws {
        try upsertCatalogItems(items, pruneRemoved: true)
    }

    /// Seeds curated catalog items if the database is empty, outdated, or missing the active catalog sentinel.
    public func seedCatalogItemsIfNeeded(_ items: [DramaCatalogItem], userDefaults: UserDefaults = .standard) {
        guard let sentinelId = items.first?.drama.id else { return }
        do {
            let storedVersion = userDefaults.integer(forKey: Self.seedVersionDefaultsKey)
            let hasSentinel = try database.reader.read { db in
                (try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM dramas WHERE id = ?", arguments: [sentinelId]) ?? 0) > 0
            }

            if storedVersion < Self.currentCatalogSeedVersion || !hasSentinel {
                try replaceCatalogItems(items)
                userDefaults.set(Self.currentCatalogSeedVersion, forKey: Self.seedVersionDefaultsKey)
            }
        } catch {
            // Keep resilient if database is locked or migrating
        }
    }

    /// Fetches the total number of drama series stored locally in SQLite.
    public func fetchTotalDramaCount() throws -> Int {
        try database.reader.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM dramas") ?? 0
        }
    }

    /// Fetches the total number of episodes stored locally in SQLite.
    public func fetchTotalEpisodeCount() throws -> Int {
        try database.reader.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM episodes") ?? 0
        }
    }

    /// Fetches all dramas and their corresponding episodes as coupled catalog items.
    public func fetchAllCatalogItems() throws -> [DramaCatalogItem] {
        let dramas = try fetchAllDramas()
        return try dramas.map { drama in
            let episodes = try fetchEpisodes(dramaId: drama.id)
            return DramaCatalogItem(drama: drama, episodes: episodes)
        }
    }

    /// Fetches all bookmarked dramas ordered by most recently updated.
    public func fetchBookmarkedDramas() throws -> [Drama] {
        try database.reader.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT * FROM dramas WHERE is_bookmarked = 1 ORDER BY updated_at DESC, rowid ASC"
            )
            return rows.compactMap { self.parseDrama(from: $0) }
        }
    }

    /// Searches episodes by matching title, synopsis, or episode number across the database.
    public func searchEpisodes(query: String, limit: Int = 50) throws -> [Episode] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return try database.reader.read { db in
            let pattern = "%\(trimmed)%"
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM episodes
                WHERE title LIKE ? OR synopsis LIKE ? OR CAST(episode_number AS TEXT) = ?
                ORDER BY episode_number ASC LIMIT ?
                """,
                arguments: [pattern, pattern, trimmed, limit]
            )
            return rows.compactMap { self.parseEpisode(from: $0) }
        }
    }

    /// Fetches the most recently updated playback progress record across all dramas.
    public func fetchLatestPlaybackProgress() throws -> PlaybackProgress? {
        try database.reader.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM playback_progress ORDER BY updated_at DESC LIMIT 1") else {
                return nil
            }
            return self.parsePlaybackProgress(from: row)
        }
    }

    /// Fetches all active playback progress records ordered by most recently watched.
    public func fetchAllPlaybackProgress() throws -> [PlaybackProgress] {
        try database.reader.read { db in
            let rows = try Row.fetchAll(db, sql: "SELECT * FROM playback_progress ORDER BY updated_at DESC")
            return rows.compactMap { self.parsePlaybackProgress(from: $0) }
        }
    }

    private func pruneStaleEpisodes(_ db: Database, dramaId: String, validEpisodes: [Episode]) throws {
        guard !validEpisodes.isEmpty else {
            try db.execute(sql: "DELETE FROM episodes WHERE drama_id = ?", arguments: [dramaId])
            return
        }
        let validIds = validEpisodes.map(\.id)
        let placeholders = Array(repeating: "?", count: validIds.count).joined(separator: ", ")
        var args: [DatabaseValueConvertible] = [dramaId]
        args.append(contentsOf: validIds)
        try db.execute(
            sql: "DELETE FROM episodes WHERE drama_id = ? AND id NOT IN (\(placeholders))",
            arguments: StatementArguments(args)
        )
    }
}
