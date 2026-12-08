import Foundation
import AVFoundation
import ReelCore

/// High-performance AVPlayer pool coordinator enforcing a strict 3-player sliding window
/// (Previous, Current, Next) to prevent memory bloat, audio collisions, and decoder starvation.
@MainActor
public final class PlayerPoolCoordinator: ObservableObject {
    public static let shared = PlayerPoolCoordinator()
    public static let supportedPlaybackRates: [Float] = [1.0, 1.25, 1.5, 2.0]

    @Published public private(set) var currentEpisode: Episode?
    @Published public private(set) var currentEpisodes: [Episode] = []
    @Published public private(set) var currentDramaTitle: String = ""
    @Published public private(set) var currentDramaCoverURL: URL?
    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var isBuffering: Bool = true
    @Published public private(set) var hasRenderedFirstFrame: Bool = false
    @Published public private(set) var currentPlayhead: Double = 0.0
    @Published public private(set) var totalDuration: Double = 0.0
    @Published public private(set) var playbackRate: Float = 1.0
    @Published public private(set) var isMuted: Bool = false
    @Published public private(set) var playbackError: String?
    public var onProgressUpdate: ((Episode, Double, Double) -> Void)?

    public var hasPreviousEpisode: Bool { currentIndex > 0 }
    public var hasNextEpisode: Bool { currentIndex + 1 < episodes.count }
    public var nextEpisode: Episode? { hasNextEpisode ? episodes[currentIndex + 1] : nil }
    public var previousEpisode: Episode? { hasPreviousEpisode ? episodes[currentIndex - 1] : nil }
    public var currentEpisodeIndex: Int { currentIndex }
    public var activePlayer: AVPlayer? { currentPlayer }

    private var currentPlayer: AVPlayer?, nextPlayer: AVPlayer?, previousPlayer: AVPlayer?
    private var timeObserverToken: Any?, itemEndObserver: Any?, itemFailedObserver: Any?
    private var statusObservation: NSKeyValueObservation?
    private var episodes: [Episode] = [], currentIndex: Int = 0, lastProgressReport: Date = .distantPast

    public init() {
        #if os(iOS)
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playback, mode: .moviePlayback); try? audio.setActive(true)
        #endif
    }

    public func loadEpisodes(_ episodeList: [Episode], dramaTitle: String? = nil, coverURL: URL? = nil, startingAt index: Int = 0, initialSeek: Double = 0.0) {
        guard !episodeList.isEmpty else { return }
        episodes = episodeList; currentEpisodes = episodeList
        currentIndex = max(0, min(index, episodeList.count - 1))
        if let title = dramaTitle, !title.isEmpty { currentDramaTitle = title }
        if coverURL != nil || dramaTitle != nil { currentDramaCoverURL = coverURL }
        rebuildPlayerPool()
        if initialSeek > 0 { seek(to: initialSeek) }
    }

    public func advanceToNextEpisode() {
        guard currentIndex + 1 < episodes.count else { currentPlayer?.pause(); isPlaying = false; return }
        reportProgress(); releasePlayer(&previousPlayer); detachObservers()
        currentPlayer?.pause()
        previousPlayer = currentPlayer; currentIndex += 1
        currentPlayer = nextPlayer; nextPlayer = nil
        currentEpisode = episodes[currentIndex]
        activateCurrentPlayer()
        nextPlayer = makePlayer(at: currentIndex + 1)
    }

    public func returnToPreviousEpisode() {
        guard currentIndex > 0 else { return }
        reportProgress(); releasePlayer(&nextPlayer); detachObservers()
        currentPlayer?.pause()
        nextPlayer = currentPlayer; currentIndex -= 1
        currentPlayer = previousPlayer; previousPlayer = nil
        currentEpisode = episodes[currentIndex]
        activateCurrentPlayer()
        previousPlayer = makePlayer(at: currentIndex - 1)
    }

    public func retryCurrentEpisode() {
        guard currentIndex < episodes.count else { return }
        detachObservers(); releasePlayer(&currentPlayer); currentEpisode = episodes[currentIndex]; activateCurrentPlayer()
    }

    public func togglePlayPause() { guard currentPlayer != nil else { return }; isPlaying ? pause() : resume() }
    public func pause() { guard isPlaying, let p = currentPlayer else { return }; p.pause(); isPlaying = false; reportProgress() }
    public func resume() {
        guard !isPlaying, let p = currentPlayer else { return }
        p.isMuted = isMuted; p.play(); if playbackRate != 1.0 { p.rate = playbackRate }; isPlaying = true; reportProgress()
    }
    public func setPlaybackRate(_ rate: Float) { playbackRate = rate; if isPlaying { currentPlayer?.rate = rate } }
    public func cyclePlaybackRate() {
        let rates = Self.supportedPlaybackRates
        setPlaybackRate(rates[((rates.firstIndex(of: playbackRate) ?? 0) + 1) % rates.count])
    }
    public func toggleMute() { isMuted.toggle(); [currentPlayer, nextPlayer, previousPlayer].forEach { $0?.isMuted = isMuted } }
    public func markFirstFrameRendered() { isBuffering = false; hasRenderedFirstFrame = true; playbackError = nil }

    public func seek(to seconds: Double) {
        guard let player = currentPlayer else { return }
        currentPlayhead = seconds
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        reportProgress()
    }

    public func cleanupAllPlayers() {
        detachObservers()
        releasePlayer(&currentPlayer); releasePlayer(&nextPlayer); releasePlayer(&previousPlayer)
        hasRenderedFirstFrame = false; isBuffering = true; isPlaying = false; playbackError = nil
    }

    private func rebuildPlayerPool() {
        cleanupAllPlayers()
        guard currentIndex < episodes.count else { return }
        currentEpisode = episodes[currentIndex]
        activateCurrentPlayer()
        nextPlayer = makePlayer(at: currentIndex + 1)
        previousPlayer = makePlayer(at: currentIndex - 1)
    }

    private func activateCurrentPlayer() {
        currentPlayhead = 0.0; totalDuration = currentEpisode?.durationSeconds ?? 0.0
        isBuffering = true; hasRenderedFirstFrame = false; playbackError = nil
        guard let active = currentPlayer ?? makePlayer(at: currentIndex) else {
            isBuffering = false; isPlaying = false
            playbackError = "No playable stream available for this episode."
            return
        }
        currentPlayer = active; active.isMuted = isMuted
        attachObservers(to: active)
        active.play()
        if playbackRate != 1.0 { active.rate = playbackRate }
        isPlaying = true
    }

    private func makePlayer(at index: Int) -> AVPlayer? {
        guard index >= 0, index < episodes.count, let url = episodes[index].primaryStreamURL else { return nil }
        let player = AVPlayer(playerItem: AVPlayerItem(url: url))
        player.actionAtItemEnd = .none; player.isMuted = isMuted
        return player
    }

    private func reportProgress() {
        guard let ep = currentEpisode else { return }
        lastProgressReport = Date(); onProgressUpdate?(ep, currentPlayhead, totalDuration)
    }

    private func attachObservers(to player: AVPlayer) {
        detachObservers()
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            self.currentPlayhead = time.seconds
            if time.seconds > 0.05 || player.timeControlStatus == .playing { self.markFirstFrameRendered() }
            if let dur = player.currentItem?.duration.seconds, dur.isFinite, !dur.isNaN, dur > 0 { self.totalDuration = dur }
            if Date().timeIntervalSince(self.lastProgressReport) >= 3.0 { self.reportProgress() }
        }
        guard let item = player.currentItem else { return }
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] observed, _ in
            Task { @MainActor [weak self] in self?.handleItemStatus(observed) }
        }
        itemEndObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.advanceToNextEpisode() }
        }
        itemFailedObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] note in
            let err = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            Task { @MainActor [weak self] in self?.recordPlaybackFailure(err) }
        }
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        if item.status == .readyToPlay { markFirstFrameRendered() }
        else if item.status == .failed { recordPlaybackFailure(item.error) }
    }

    private func recordPlaybackFailure(_ error: Error?) {
        isBuffering = false; isPlaying = false
        let code = (error as NSError?)?.code
        let isOffline = code == NSURLErrorNotConnectedToInternet || code == NSURLErrorNetworkConnectionLost
        playbackError = isOffline
            ? "No internet connection. Reconnect and tap retry."
            : "Unable to stream this episode right now. Tap retry to reload."
    }

    private func detachObservers() {
        if let token = timeObserverToken { currentPlayer?.removeTimeObserver(token); timeObserverToken = nil }
        if let endObs = itemEndObserver { NotificationCenter.default.removeObserver(endObs); itemEndObserver = nil }
        if let failObs = itemFailedObserver { NotificationCenter.default.removeObserver(failObs); itemFailedObserver = nil }
        statusObservation?.invalidate(); statusObservation = nil
    }

    private func releasePlayer(_ player: inout AVPlayer?) { player?.pause(); player?.replaceCurrentItem(with: nil); player = nil }
}
