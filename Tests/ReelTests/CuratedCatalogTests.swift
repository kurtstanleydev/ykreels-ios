import XCTest
@testable import ReelCore
@testable import ReelEngine

final class CuratedCatalogTests: XCTestCase {
    func testFeaturedDramaMetadata() async throws {
        let catalog = CuratedDramaCatalog.shared
        let drama = try await catalog.getFeaturedDrama()

        XCTAssertEqual(CuratedCatalogData.catalogVersion, 4)
        XCTAssertEqual(drama.id, CuratedCatalogData.featuredDramaId)
        XCTAssertEqual(drama.id, "married-a-ceo-reclaimed-legacy")
        XCTAssertEqual(drama.title, "Married a CEO, Reclaimed My Legacy")
        XCTAssertEqual(drama.totalEpisodes, 6)
        XCTAssertTrue(drama.genres.contains("AI Drama"))
        XCTAssertTrue(drama.genres.contains("Billionaire"))
        XCTAssertEqual(WrongMatchRightCrushData.dramaId, drama.id)
    }

    func testFeaturedDramaEpisodesCountAndIntegrity() async throws {
        let catalog = CuratedDramaCatalog.shared
        let episodes = try await catalog.getEpisodes(dramaId: CuratedCatalogData.featuredDramaId)

        XCTAssertEqual(episodes.count, 6, "Featured drama must contain all 6 verified episodes")
        XCTAssertEqual(WrongMatchRightCrushData.episodes.count, 6)

        for (index, ep) in episodes.enumerated() {
            XCTAssertEqual(ep.episodeNumber, index + 1)
            XCTAssertTrue(ep.isUnlocked, "Every episode must be 100% free and unlocked")
            XCTAssertGreaterThanOrEqual(ep.durationSeconds, 45.0, "Episode \(ep.id) must be >= 45s")
            XCTAssertNotNil(ep.primaryStreamURL, "Episode \(ep.id) must have a primary stream URL")
        }
    }

    func testCuratedCatalogStrictIntegrity() async throws {
        let items = CuratedCatalogData.allCatalogItems
        let allDramas = CuratedCatalogData.allDramas

        XCTAssertEqual(allDramas.count, 18, "Must contain all 18 verified vertical drama series")
        XCTAssertEqual(items.count, allDramas.count)

        var seenDramaIds = Set<String>()
        var seenEpisodeIds = Set<String>()
        var seenStreamURLs = Set<String>()
        var grandTotalEpisodes = 0

        for item in items {
            let drama = item.drama
            let episodes = item.episodes

            XCTAssertTrue(seenDramaIds.insert(drama.id).inserted, "Duplicate drama ID: \(drama.id)")
            XCTAssertFalse(drama.id.contains("drama-final-boss"), "Stale drama ID detected")
            XCTAssertFalse(episodes.isEmpty, "Drama \(drama.title) must have at least 1 episode")
            XCTAssertEqual(episodes.count, drama.totalEpisodes, "Drama \(drama.title) totalEpisodes must match episodes.count")

            guard let coverURL = drama.coverURL else {
                XCTFail("Drama \(drama.id) is missing coverURL")
                continue
            }
            XCTAssertEqual(coverURL.scheme, "https", "Cover URL must use HTTPS for \(drama.id)")
            XCTAssertFalse(coverURL.absoluteString.contains("images.unsplash.com"), "Stale Unsplash cover detected")

            for (offset, ep) in episodes.enumerated() {
                XCTAssertTrue(seenEpisodeIds.insert(ep.id).inserted, "Duplicate episode ID: \(ep.id)")
                XCTAssertEqual(ep.dramaId, drama.id)
                XCTAssertEqual(ep.episodeNumber, offset + 1, "Episodes must be sequentially numbered for \(drama.id)")
                XCTAssertTrue(ep.isUnlocked, "Episode \(ep.id) must be 100% unlocked")
                XCTAssertGreaterThanOrEqual(ep.durationSeconds, 45.0, "Episode \(ep.id) duration must be >= 45s")

                guard let streamURL = ep.primaryStreamURL else {
                    XCTFail("Episode \(ep.id) is missing primaryStreamURL")
                    continue
                }
                XCTAssertEqual(streamURL.scheme, "https")
                XCTAssertTrue(
                    seenStreamURLs.insert(streamURL.absoluteString).inserted,
                    "Duplicate video stream URL detected: \(streamURL.absoluteString)"
                )
            }

            grandTotalEpisodes += episodes.count
        }

        XCTAssertEqual(grandTotalEpisodes, 53, "Total verified episodes across 18 series must be 53")
        XCTAssertEqual(seenStreamURLs.count, grandTotalEpisodes, "Every episode must have a unique stream URL")

        let catalogDramas = try await CuratedDramaCatalog.shared.getAllDramas()
        XCTAssertGreaterThanOrEqual(catalogDramas.count, 18)
    }

    func testEpisodeFormatting() {
        let ep = Episode(
            id: "test",
            dramaId: "test-drama",
            episodeNumber: 1,
            title: "Test",
            durationSeconds: 105,
            streamSources: []
        )
        XCTAssertEqual(ep.formattedDuration, "1m 45s")
    }

    func testPlaybackProgressCalculation() {
        let progress = PlaybackProgress(
            dramaId: "test-drama",
            lastEpisodeId: "ep-1",
            lastEpisodeNumber: 1,
            playheadSeconds: 60,
            durationSeconds: 120
        )
        XCTAssertEqual(progress.progressRatio, 0.5, accuracy: 0.001)
        XCTAssertEqual(progress.percentageString, "50%")
    }

    func testThemeTokensAndColors() {
        XCTAssertNotNil(ReelTheme.sakuraPink)
        XCTAssertNotNil(ReelTheme.sakuraMist)
        XCTAssertNotNil(ReelTheme.sakuraGlow)
        XCTAssertEqual(ReelTheme.verticalReelAspectRatio, 9.0 / 16.0)
    }
}
