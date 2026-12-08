import XCTest
import GRDB
@testable import ReelCore
@testable import ReelDatabase

final class DramaRepositoryTests: XCTestCase {
    var database: AppDatabase!
    var repository: DramaRepository!

    override func setUpWithError() throws {
        try super.setUpWithError()
        database = try AppDatabase.makeInMemory()
        repository = DramaRepository(database: database)
    }

    override func tearDownWithError() throws {
        database = nil
        repository = nil
        try super.tearDownWithError()
    }

    func testUpsertAndFetchDrama() throws {
        let drama = Drama(
            id: "test-drama",
            title: "Test Drama Title",
            synopsis: "A test drama synopsis for database verification.",
            genres: ["Romance", "Drama"],
            tags: ["Campus"],
            totalEpisodes: 25,
            releaseYear: 2024,
            cast: ["Actor A", "Actor B"]
        )

        try repository.upsertDrama(drama)
        let fetched = try repository.fetchDrama(id: "test-drama")

        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.id, "test-drama")
        XCTAssertEqual(fetched?.title, "Test Drama Title")
        XCTAssertEqual(fetched?.totalEpisodes, 25)
        XCTAssertEqual(fetched?.genres, ["Romance", "Drama"])
        XCTAssertEqual(fetched?.cast, ["Actor A", "Actor B"])
        XCTAssertFalse(fetched?.isBookmarked ?? true)
    }

    func testToggleBookmarkPersistsAndFetchesBookmarkedDramas() throws {
        let drama1 = Drama(id: "bm-1", title: "Bookmark One", synopsis: "First", genres: ["Romance"], totalEpisodes: 3)
        let drama2 = Drama(id: "bm-2", title: "Bookmark Two", synopsis: "Second", genres: ["Suspense"], totalEpisodes: 4)
        let drama3 = Drama(id: "bm-3", title: "Unbookmarked", synopsis: "Third", genres: ["Drama"], totalEpisodes: 2)
        try repository.upsertDrama(drama1)
        try repository.upsertDrama(drama2)
        try repository.upsertDrama(drama3)

        let notificationExpectation = expectation(description: "Bookmark toggle posts catalog update")
        notificationExpectation.assertForOverFulfill = false
        let observer = NotificationCenter.default.addObserver(
            forName: .dramaCatalogDidUpdate,
            object: nil,
            queue: .main
        ) { _ in
            notificationExpectation.fulfill()
        }

        let state1 = try repository.toggleBookmark(dramaId: "bm-1")
        XCTAssertTrue(state1)
        wait(for: [notificationExpectation], timeout: 2.0)
        NotificationCenter.default.removeObserver(observer)

        XCTAssertTrue(try repository.toggleBookmark(dramaId: "bm-2"))

        let bookmarked = try repository.fetchBookmarkedDramas()
        XCTAssertEqual(Set(bookmarked.map(\.id)), Set(["bm-1", "bm-2"]))
        XCTAssertTrue(bookmarked.allSatisfy(\.isBookmarked))

        let toggledOff = try repository.toggleBookmark(dramaId: "bm-1")
        XCTAssertFalse(toggledOff)
        let remaining = try repository.fetchBookmarkedDramas()
        XCTAssertEqual(remaining.map(\.id), ["bm-2"])
    }

    func testEpisodeOperations() throws {
        let drama = Drama(
            id: "drama-ep-test",
            title: "Episode Test Drama",
            synopsis: "Synopsis",
            genres: ["Drama"],
            totalEpisodes: 2
        )
        try repository.upsertDrama(drama)

        let ep1 = Episode(
            id: "ep-01",
            dramaId: "drama-ep-test",
            episodeNumber: 1,
            title: "The Pilot",
            synopsis: "Opening scene",
            durationSeconds: 100,
            streamSources: []
        )
        let ep2 = Episode(
            id: "ep-02",
            dramaId: "drama-ep-test",
            episodeNumber: 2,
            title: "The Conflict",
            synopsis: "Rising tension",
            durationSeconds: 110,
            streamSources: []
        )

        try repository.upsertEpisodes([ep1, ep2])

        let episodes = try repository.fetchEpisodes(dramaId: "drama-ep-test")
        XCTAssertEqual(episodes.count, 2)
        XCTAssertEqual(episodes[0].title, "The Pilot")
        XCTAssertEqual(episodes[1].title, "The Conflict")

        try repository.updateDownloadState(episodeId: "ep-01", downloadState: .downloaded(localPath: "/tmp/ep1.mp4"))
        let updatedEp = try repository.fetchEpisode(id: "ep-01")
        XCTAssertTrue(updatedEp?.downloadState.isDownloaded == true)
    }

    func testPlaybackProgressAndWatchHistory() throws {
        let drama = Drama(
            id: "drama-progress",
            title: "Progress Drama",
            synopsis: "Synopsis",
            genres: ["Romance"],
            totalEpisodes: 5
        )
        try repository.upsertDrama(drama)

        let ep = Episode(
            id: "ep-prog-1",
            dramaId: "drama-progress",
            episodeNumber: 1,
            title: "Episode 1",
            durationSeconds: 100,
            streamSources: []
        )
        try repository.upsertEpisode(ep)

        let progress = PlaybackProgress(
            dramaId: "drama-progress",
            lastEpisodeId: "ep-prog-1",
            lastEpisodeNumber: 1,
            playheadSeconds: 45.0,
            durationSeconds: 100.0
        )
        try repository.upsertPlaybackProgress(progress)

        let fetchedProgress = try repository.fetchPlaybackProgress(dramaId: "drama-progress")
        guard let fetched = fetchedProgress else {
            XCTFail("Expected fetched progress to not be nil")
            return
        }
        XCTAssertEqual(fetched.playheadSeconds, 45.0)
        XCTAssertEqual(fetched.progressRatio, 0.45, accuracy: 0.001)

        let history = WatchHistory(
            id: "hist-1",
            dramaId: "drama-progress",
            episodeId: "ep-prog-1",
            episodeNumber: 1
        )
        try repository.recordWatchHistory(history)

        let historyList = try repository.fetchWatchHistory(limit: 10)
        XCTAssertEqual(historyList.count, 1)
        XCTAssertEqual(historyList.first?.episodeId, "ep-prog-1")
    }

    func testFetchAllPlaybackProgressOrderedByMostRecent() throws {
        let now = Date()
        for idx in 1...3 {
            let drama = Drama(id: "d-\(idx)", title: "Drama \(idx)", synopsis: "Test", genres: ["Drama"], totalEpisodes: 1)
            let ep = Episode(id: "e-\(idx)", dramaId: drama.id, episodeNumber: 1, title: "Ep 1", durationSeconds: 120, streamSources: [])
            try repository.upsertDrama(drama)
            try repository.upsertEpisode(ep)
        }

        try repository.upsertPlaybackProgress(
            PlaybackProgress(dramaId: "d-1", lastEpisodeId: "e-1", lastEpisodeNumber: 1, playheadSeconds: 20, durationSeconds: 120, updatedAt: now.addingTimeInterval(-300))
        )
        try repository.upsertPlaybackProgress(
            PlaybackProgress(dramaId: "d-2", lastEpisodeId: "e-2", lastEpisodeNumber: 1, playheadSeconds: 60, durationSeconds: 120, updatedAt: now)
        )
        try repository.upsertPlaybackProgress(
            PlaybackProgress(dramaId: "d-3", lastEpisodeId: "e-3", lastEpisodeNumber: 1, playheadSeconds: 40, durationSeconds: 120, updatedAt: now.addingTimeInterval(-100))
        )

        let allProgress = try repository.fetchAllPlaybackProgress()
        XCTAssertEqual(allProgress.map(\.dramaId), ["d-2", "d-3", "d-1"])

        let latest = try repository.fetchLatestPlaybackProgress()
        XCTAssertEqual(latest?.dramaId, "d-2")
    }

    func testReplaceCatalogItemsPrunesStaleAndPreservesBookmarksAndProgress() throws {
        let staleDrama = Drama(id: "stale-drama", title: "Old Stale", synopsis: "Remove me", genres: ["Drama"], totalEpisodes: 1)
        let staleEp = Episode(id: "ep-stale-1", dramaId: staleDrama.id, episodeNumber: 1, title: "Stale Ep", durationSeconds: 60, streamSources: [])

        let keepDrama = Drama(id: "keep-drama", title: "Keep Old Title", synopsis: "Original", genres: ["Romance"], totalEpisodes: 2)
        let keepEp1 = Episode(id: "ep-keep-1", dramaId: keepDrama.id, episodeNumber: 1, title: "Ep 1", durationSeconds: 90, streamSources: [])
        let obsoleteEp2 = Episode(id: "ep-keep-obsolete", dramaId: keepDrama.id, episodeNumber: 2, title: "Obsolete", durationSeconds: 90, streamSources: [])

        try repository.upsertCatalogItems([
            DramaCatalogItem(drama: staleDrama, episodes: [staleEp]),
            DramaCatalogItem(drama: keepDrama, episodes: [keepEp1, obsoleteEp2])
        ])

        XCTAssertTrue(try repository.toggleBookmark(dramaId: keepDrama.id))
        try repository.updateDownloadState(episodeId: keepEp1.id, downloadState: .downloaded(localPath: "/tmp/keep1.mp4"))
        try repository.upsertPlaybackProgress(
            PlaybackProgress(dramaId: keepDrama.id, lastEpisodeId: keepEp1.id, lastEpisodeNumber: 1, playheadSeconds: 42.5, durationSeconds: 90)
        )
        try repository.upsertPlaybackProgress(
            PlaybackProgress(dramaId: staleDrama.id, lastEpisodeId: staleEp.id, lastEpisodeNumber: 1, playheadSeconds: 12.0, durationSeconds: 60)
        )

        let updatedKeepDrama = Drama(id: "keep-drama", title: "Keep Refreshed Title", synopsis: "Updated", genres: ["Romance"], totalEpisodes: 2, isBookmarked: false)
        let updatedKeepEp1 = Episode(id: "ep-keep-1", dramaId: keepDrama.id, episodeNumber: 1, title: "Ep 1 Remastered", durationSeconds: 95, streamSources: [], downloadState: .notDownloaded)
        let newKeepEp2 = Episode(id: "ep-keep-2-new", dramaId: keepDrama.id, episodeNumber: 2, title: "Ep 2 Fresh", durationSeconds: 100, streamSources: [])

        let freshDrama = Drama(id: "fresh-drama", title: "Brand New Series", synopsis: "New", genres: ["Suspense"], totalEpisodes: 1)
        let freshEp = Episode(id: "ep-fresh-1", dramaId: freshDrama.id, episodeNumber: 1, title: "Pilot", durationSeconds: 110, streamSources: [])

        try repository.replaceCatalogItems([
            DramaCatalogItem(drama: updatedKeepDrama, episodes: [updatedKeepEp1, newKeepEp2]),
            DramaCatalogItem(drama: freshDrama, episodes: [freshEp])
        ])

        XCTAssertNil(try repository.fetchDrama(id: staleDrama.id), "Stale drama must be pruned")
        XCTAssertNil(try repository.fetchPlaybackProgress(dramaId: staleDrama.id), "Stale progress must cascade-delete")
        XCTAssertEqual(try repository.fetchTotalDramaCount(), 2)
        XCTAssertEqual(try repository.fetchTotalEpisodeCount(), 3)

        let reloadedKeep = try repository.fetchDrama(id: keepDrama.id)
        XCTAssertEqual(reloadedKeep?.title, "Keep Refreshed Title")
        XCTAssertTrue(reloadedKeep?.isBookmarked == true, "Bookmark must survive catalog replacement")

        let keepEpisodes = try repository.fetchEpisodes(dramaId: keepDrama.id)
        XCTAssertEqual(keepEpisodes.map(\.id), ["ep-keep-1", "ep-keep-2-new"])
        XCTAssertTrue(keepEpisodes.first?.downloadState.isDownloaded == true, "Download state must survive catalog replacement")

        let preservedProgress = try repository.fetchPlaybackProgress(dramaId: keepDrama.id)
        XCTAssertEqual(preservedProgress?.playheadSeconds ?? -1, 42.5, accuracy: 0.001)
        XCTAssertNotNil(try repository.fetchDrama(id: freshDrama.id))
    }

    func testUpsertCatalogItemsWithoutPruningRetainsExistingAndPreservesBookmarks() throws {
        let existing = Drama(id: "existing-1", title: "Existing", synopsis: "Keep", genres: ["Drama"], totalEpisodes: 1)
        let existingEp = Episode(id: "ep-ex-1", dramaId: existing.id, episodeNumber: 1, title: "Ep 1", durationSeconds: 80, streamSources: [])
        try repository.upsertCatalogItems([DramaCatalogItem(drama: existing, episodes: [existingEp])])
        XCTAssertTrue(try repository.toggleBookmark(dramaId: existing.id))

        let incoming = Drama(id: "incoming-2", title: "Incoming", synopsis: "Add", genres: ["Romance"], totalEpisodes: 1)
        let incomingEp = Episode(id: "ep-in-1", dramaId: incoming.id, episodeNumber: 1, title: "Ep 1", durationSeconds: 85, streamSources: [])
        try repository.upsertCatalogItems([DramaCatalogItem(drama: incoming, episodes: [incomingEp])], pruneRemoved: false)

        XCTAssertEqual(try repository.fetchTotalDramaCount(), 2)
        XCTAssertTrue(try repository.fetchDrama(id: existing.id)?.isBookmarked == true)
    }

    func testSeedCatalogItemsIfNeededMigratesOutdatedSeedVersion() throws {
        let suiteName = "ykreels.seed.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let legacyDrama = Drama(id: "legacy-obsolete-series", title: "Legacy", synopsis: "Old", genres: ["Drama"], totalEpisodes: 1)
        let legacyEp = Episode(id: "ep-legacy-1", dramaId: legacyDrama.id, episodeNumber: 1, title: "Old Ep", durationSeconds: 50, streamSources: [])
        try repository.upsertCatalogItems([DramaCatalogItem(drama: legacyDrama, episodes: [legacyEp])])
        defaults.set(DramaRepository.currentCatalogSeedVersion - 1, forKey: DramaRepository.seedVersionDefaultsKey)

        let v4Drama = Drama(id: "v4-sentinel-series", title: "Verified V4 Series", synopsis: "Fresh", genres: ["AI Drama"], totalEpisodes: 1)
        let v4Ep = Episode(id: "ep-v4-1", dramaId: v4Drama.id, episodeNumber: 1, title: "Episode 1", durationSeconds: 90, streamSources: [])
        repository.seedCatalogItemsIfNeeded([DramaCatalogItem(drama: v4Drama, episodes: [v4Ep])], userDefaults: defaults)

        XCTAssertNil(try repository.fetchDrama(id: legacyDrama.id), "Outdated seed version must prune legacy rows")
        XCTAssertNotNil(try repository.fetchDrama(id: v4Drama.id))
        XCTAssertEqual(defaults.integer(forKey: DramaRepository.seedVersionDefaultsKey), DramaRepository.currentCatalogSeedVersion)
    }

    func testSearchDramasWithFTS5() throws {
        let drama1 = Drama(
            id: "d1",
            title: "Wrong Match, Right Crush",
            synopsis: "College freshman Nora mistakenly texts Beckett.",
            genres: ["Romance"],
            totalEpisodes: 25,
            cast: ["Nora", "Theo", "Beckett"]
        )
        let drama2 = Drama(
            id: "d2",
            title: "Billionaire Heir Revenge",
            synopsis: "Corporate courtroom rivalry and drama.",
            genres: ["Suspense"],
            totalEpisodes: 30,
            cast: ["Marcus", "Elena"]
        )
        try repository.upsertDrama(drama1)
        try repository.upsertDrama(drama2)

        let searchByTitle = try repository.searchDramas(query: "Wrong")
        XCTAssertEqual(searchByTitle.count, 1)
        XCTAssertEqual(searchByTitle.first?.id, "d1")

        let searchByCharacter = try repository.searchDramas(query: "Marcus")
        XCTAssertEqual(searchByCharacter.count, 1)
        XCTAssertEqual(searchByCharacter.first?.id, "d2")

        let searchWithSpecialChars = try repository.searchDramas(query: "Wrong - Match (Lead)")
        XCTAssertFalse(searchWithSpecialChars.isEmpty)
    }

    func testSeedCuratedDramasIfNeeded() throws {
        let drama = Drama(
            id: "seed-drama",
            title: "Seed Drama",
            synopsis: "Synopsis",
            genres: ["Romance"],
            totalEpisodes: 1
        )
        let ep = Episode(
            id: "seed-ep-1",
            dramaId: "seed-drama",
            episodeNumber: 1,
            title: "Seed Ep",
            durationSeconds: 90,
            streamSources: []
        )
        repository.seedCuratedDramasIfNeeded(drama: drama, episodes: [ep])

        let fetchedDrama = try repository.fetchDrama(id: "seed-drama")
        XCTAssertNotNil(fetchedDrama)
        let fetchedEps = try repository.fetchEpisodes(dramaId: "seed-drama")
        XCTAssertEqual(fetchedEps.count, 1)

        repository.seedCuratedDramasIfNeeded(drama: drama, episodes: [ep])
        let reFetchedEps = try repository.fetchEpisodes(dramaId: "seed-drama")
        XCTAssertEqual(reFetchedEps.count, 1)
    }

    func testDownloadStateExplicitCodableRoundtrip() throws {
        let states: [DownloadState] = [
            .notDownloaded,
            .downloading(progress: 0.45),
            .downloaded(localPath: "/var/mobile/ep1.mp4"),
            .failed(error: "Network timeout")
        ]

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        for state in states {
            let data = try encoder.encode(state)
            let decoded = try decoder.decode(DownloadState.self, from: data)
            XCTAssertEqual(state, decoded)
        }

        let plainStringData = Data("\"notDownloaded\"".utf8)
        let decodedPlain = try decoder.decode(DownloadState.self, from: plainStringData)
        XCTAssertEqual(decodedPlain, .notDownloaded)
    }

    func testSearchEpisodesAcrossDramas() throws {
        let drama = Drama(id: "drama-search-ep", title: "Search Drama", synopsis: "Test", genres: ["Drama"], totalEpisodes: 2)
        try repository.upsertDrama(drama)
        let ep1 = Episode(id: "ep-s1", dramaId: "drama-search-ep", episodeNumber: 1, title: "Secret Encounter", synopsis: "Opening scene", durationSeconds: 90, streamSources: [])
        let ep2 = Episode(id: "ep-s2", dramaId: "drama-search-ep", episodeNumber: 2, title: "Midnight Confession", synopsis: "Drama intensifies", durationSeconds: 95, streamSources: [])
        try repository.upsertEpisodes([ep1, ep2])

        let matches = try repository.searchEpisodes(query: "Secret")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.id, "ep-s1")

        let numMatches = try repository.searchEpisodes(query: "2")
        XCTAssertTrue(numMatches.contains(where: { $0.id == "ep-s2" }))
    }
}
