import XCTest
@testable import ReelCore
@testable import ReelPlayer

@MainActor
final class PlayerPoolCoordinatorTests: XCTestCase {
    var coordinator: PlayerPoolCoordinator!
    var sampleEpisodes: [Episode]!

    override func setUp() async throws {
        try await super.setUp()
        coordinator = PlayerPoolCoordinator()
        sampleEpisodes = (1...5).map { number in
            Episode(
                id: "test-ep-\(number)",
                dramaId: "test-drama",
                episodeNumber: number,
                title: "Episode \(number)",
                durationSeconds: 90.0 + Double(number * 5),
                streamSources: [
                    StreamSource(
                        id: "src-\(number)",
                        url: URL(string: "https://example.com/streams/ep\(number).mp4")!,
                        format: .mp4,
                        quality: .fhd1080p,
                        isDefault: true
                    )
                ]
            )
        }
    }

    override func tearDown() async throws {
        coordinator.cleanupAllPlayers()
        coordinator = nil
        sampleEpisodes = nil
        try await super.tearDown()
    }

    func testLoadEpisodesAndRebuildPool() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)

        XCTAssertNotNil(coordinator.currentEpisode)
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 1)
        XCTAssertNotNil(coordinator.activePlayer)
        XCTAssertTrue(coordinator.isPlaying)
        XCTAssertNil(coordinator.playbackError)
    }

    func testAdvanceAndRewindEpisodes() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 1)

        coordinator.advanceToNextEpisode()
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 2)

        coordinator.advanceToNextEpisode()
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 3)

        coordinator.returnToPreviousEpisode()
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 2)
    }

    func testBoundaryConditions() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        coordinator.returnToPreviousEpisode()
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, 1)
        XCTAssertFalse(coordinator.hasPreviousEpisode)

        let lastIndex = sampleEpisodes.count - 1
        coordinator.loadEpisodes(sampleEpisodes, startingAt: lastIndex)
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, sampleEpisodes.count)
        XCTAssertFalse(coordinator.hasNextEpisode)

        // Advancing past the final episode must pause cleanly without overflowing index
        coordinator.advanceToNextEpisode()
        XCTAssertEqual(coordinator.currentEpisode?.episodeNumber, sampleEpisodes.count)
        XCTAssertFalse(coordinator.isPlaying)
    }

    func testCyclePlaybackRateAndResumePreservesSpeed() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertEqual(coordinator.playbackRate, 1.0)

        coordinator.cyclePlaybackRate()
        XCTAssertEqual(coordinator.playbackRate, 1.25)

        coordinator.cyclePlaybackRate()
        XCTAssertEqual(coordinator.playbackRate, 1.5)

        coordinator.cyclePlaybackRate()
        XCTAssertEqual(coordinator.playbackRate, 2.0)

        coordinator.pause()
        XCTAssertFalse(coordinator.isPlaying)
        coordinator.resume()
        XCTAssertTrue(coordinator.isPlaying)
        XCTAssertEqual(coordinator.playbackRate, 2.0)

        coordinator.cyclePlaybackRate()
        XCTAssertEqual(coordinator.playbackRate, 1.0)
    }

    func testToggleMutePropagatesAcrossPoolTransitions() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertFalse(coordinator.isMuted)
        XCTAssertEqual(coordinator.activePlayer?.isMuted, false)

        coordinator.toggleMute()
        XCTAssertTrue(coordinator.isMuted)
        XCTAssertEqual(coordinator.activePlayer?.isMuted, true)

        coordinator.advanceToNextEpisode()
        XCTAssertTrue(coordinator.isMuted)
        XCTAssertEqual(coordinator.activePlayer?.isMuted, true)

        coordinator.toggleMute()
        XCTAssertFalse(coordinator.isMuted)
        XCTAssertEqual(coordinator.activePlayer?.isMuted, false)
    }

    func testPlaybackErrorOnMissingStreamAndRetryCurrentEpisode() {
        let brokenEpisode = Episode(
            id: "broken-ep-1",
            dramaId: "broken-drama",
            episodeNumber: 1,
            title: "No Stream Episode",
            durationSeconds: 90.0,
            streamSources: []
        )

        coordinator.loadEpisodes([brokenEpisode], startingAt: 0)
        XCTAssertNotNil(coordinator.playbackError)
        XCTAssertFalse(coordinator.isPlaying)
        XCTAssertFalse(coordinator.isBuffering)
        XCTAssertNil(coordinator.activePlayer)

        // Load valid episodes and verify retry replaces the active player cleanly
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 1)
        XCTAssertNil(coordinator.playbackError)
        let originalPlayer = coordinator.activePlayer
        XCTAssertNotNil(originalPlayer)

        coordinator.seek(to: 25.0)
        XCTAssertEqual(coordinator.currentPlayhead, 25.0)

        coordinator.retryCurrentEpisode()
        XCTAssertNil(coordinator.playbackError)
        XCTAssertTrue(coordinator.isPlaying)
        XCTAssertEqual(coordinator.currentPlayhead, 0.0)
        XCTAssertNotNil(coordinator.activePlayer)
        XCTAssertFalse(coordinator.activePlayer === originalPlayer, "Retry must instantiate a fresh AVPlayer")
    }

    func testStrictThreePlayerPoolSlidingWindow() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        var seenPlayers: [ObjectIdentifier] = []

        for expectedIndex in 0..<sampleEpisodes.count {
            XCTAssertEqual(coordinator.currentEpisodeIndex, expectedIndex)
            guard let player = coordinator.activePlayer else {
                XCTFail("Expected activePlayer at index \(expectedIndex)")
                return
            }
            seenPlayers.append(ObjectIdentifier(player))
            if expectedIndex + 1 < sampleEpisodes.count {
                coordinator.advanceToNextEpisode()
            }
        }

        // Verify adjacent previous player is reused on immediate rewind (warm 3-player window)
        let prevExpectedPlayer = coordinator.activePlayer
        coordinator.returnToPreviousEpisode()
        XCTAssertEqual(coordinator.currentEpisodeIndex, sampleEpisodes.count - 2)
        XCTAssertNotNil(coordinator.activePlayer)
        XCTAssertFalse(coordinator.activePlayer === prevExpectedPlayer)

        // Stepping back forward reuses the warm nextPlayer slot
        coordinator.advanceToNextEpisode()
        XCTAssertTrue(coordinator.activePlayer === prevExpectedPlayer)
        XCTAssertEqual(Set(seenPlayers).count, sampleEpisodes.count)
    }

    func testPlaybackRateAndPause() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        coordinator.setPlaybackRate(1.5)
        XCTAssertEqual(coordinator.playbackRate, 1.5)

        coordinator.togglePlayPause()
        XCTAssertFalse(coordinator.isPlaying)

        coordinator.togglePlayPause()
        XCTAssertTrue(coordinator.isPlaying)
    }

    func testCleanupAllPlayers() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertNotNil(coordinator.activePlayer)

        coordinator.cleanupAllPlayers()
        XCTAssertNil(coordinator.activePlayer)
        XCTAssertNil(coordinator.playbackError)
    }

    func testInitialSeek() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0, initialSeek: 30.0)
        XCTAssertEqual(coordinator.currentPlayhead, 30.0)
    }

    func testProgressReportingThrottled() {
        var reportedEpisode: Episode?
        var reportedPlayhead: Double = 0.0

        coordinator.onProgressUpdate = { ep, head, _ in
            reportedEpisode = ep
            reportedPlayhead = head
        }

        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        coordinator.seek(to: 42.0)

        XCTAssertEqual(reportedEpisode?.episodeNumber, 1)
        XCTAssertEqual(reportedPlayhead, 42.0)
    }

    func testDramaTitleHandling() {
        coordinator.loadEpisodes(sampleEpisodes, dramaTitle: "Custom Title", startingAt: 0)
        XCTAssertEqual(coordinator.currentDramaTitle, "Custom Title")
    }

    func testCoverURLAndBufferingState() {
        let testURL = URL(string: "https://example.com/cover.jpg")
        coordinator.loadEpisodes(sampleEpisodes, dramaTitle: "Test Cover", coverURL: testURL, startingAt: 0)
        XCTAssertEqual(coordinator.currentDramaCoverURL, testURL)
        XCTAssertTrue(coordinator.isBuffering)
        XCTAssertFalse(coordinator.hasRenderedFirstFrame)
    }

    func testExplicitPauseAndResume() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertTrue(coordinator.isPlaying)

        coordinator.pause()
        XCTAssertFalse(coordinator.isPlaying)

        coordinator.resume()
        XCTAssertTrue(coordinator.isPlaying)
    }

    func testMarkFirstFrameRendered() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertTrue(coordinator.isBuffering)
        XCTAssertFalse(coordinator.hasRenderedFirstFrame)

        coordinator.markFirstFrameRendered()
        XCTAssertFalse(coordinator.isBuffering)
        XCTAssertTrue(coordinator.hasRenderedFirstFrame)
    }

    func testAdjacentEpisodeNavigationFlags() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        XCTAssertFalse(coordinator.hasPreviousEpisode)
        XCTAssertTrue(coordinator.hasNextEpisode)
        XCTAssertNil(coordinator.previousEpisode)
        XCTAssertEqual(coordinator.nextEpisode?.episodeNumber, 2)
        XCTAssertEqual(coordinator.currentEpisodeIndex, 0)

        coordinator.advanceToNextEpisode()
        XCTAssertTrue(coordinator.hasPreviousEpisode)
        XCTAssertEqual(coordinator.previousEpisode?.episodeNumber, 1)
        XCTAssertEqual(coordinator.currentEpisodeIndex, 1)

        coordinator.returnToPreviousEpisode()
        XCTAssertFalse(coordinator.hasPreviousEpisode)
        XCTAssertEqual(coordinator.currentEpisodeIndex, 0)
    }

    func testRapidAdvanceBoundaries() {
        coordinator.loadEpisodes(sampleEpisodes, startingAt: 0)
        for _ in 0..<sampleEpisodes.count + 5 {
            coordinator.advanceToNextEpisode()
        }
        XCTAssertEqual(coordinator.currentEpisodeIndex, sampleEpisodes.count - 1)
        XCTAssertFalse(coordinator.hasNextEpisode)

        for _ in 0..<sampleEpisodes.count + 5 {
            coordinator.returnToPreviousEpisode()
        }
        XCTAssertEqual(coordinator.currentEpisodeIndex, 0)
        XCTAssertFalse(coordinator.hasPreviousEpisode)
    }
}
