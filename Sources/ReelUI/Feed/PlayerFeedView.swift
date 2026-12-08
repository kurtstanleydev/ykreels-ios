import SwiftUI
import ReelCore
import ReelDatabase
import ReelEngine
import ReelPlayer

#if canImport(UIKit)
import UIKit
#endif

/// Fullscreen edge-to-edge 9:16 vertical short-drama cinema player feed.
/// Delivers zero-latency AVPlayer playback, spring-physics episode paging,
/// 0ms keyframe buffering posters, stream recovery, and SQLite bookmark persistence.
@MainActor
public struct PlayerFeedView: View {
    @StateObject private var coordinator = PlayerPoolCoordinator.shared
    @State private var showingEpisodeDrawer: Bool = false
    @State private var isLiked: Bool = false
    @State private var isBookmarked: Bool = false
    @State private var showHeartAnimation: Bool = false
    @State private var showPlayPausePulse: Bool = false
    @State private var isHUDVisible: Bool = true
    @State private var autoHideTask: Task<Void, Never>?
    @State private var singleTapTask: Task<Void, Never>?
    @State private var lastTapTime: Date = .distantPast
    @State private var dragOffsetY: CGFloat = 0.0
    @State private var isPaging: Bool = false

    public init() {}

    public var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                ReelTheme.pureBlack.ignoresSafeArea()
                previousEpisodeLayer(size: size)
                activeVideoLayer(size: size)
                nextEpisodeLayer(size: size)
                videoTapSurface(size: size)
                hudOverlayLayer
                if showPlayPausePulse { ReelPlayPausePulseView(isPlaying: coordinator.isPlaying) }
                if showHeartAnimation { ReelHeartBurstView(isVisible: showHeartAnimation) }
                streamErrorLayer
            }
            .frame(width: size.width, height: size.height)
            .gesture(verticalPagingGesture(screenHeight: size.height))
        }
        .ignoresSafeArea()
        .onAppear { handleOnAppear() }
        .onDisappear { handleOnDisappear() }
        .onChange(of: coordinator.currentEpisode?.dramaId) { _, _ in syncBookmarkState() }
        .onReceive(NotificationCenter.default.publisher(for: .dramaCatalogDidUpdate)) { _ in syncBookmarkState() }
        .sheet(isPresented: $showingEpisodeDrawer) { episodeDrawerSheet }
    }

    // MARK: - Video & Paging Layers
    @ViewBuilder
    private func previousEpisodeLayer(size: CGSize) -> some View {
        if dragOffsetY > 0, let prevEpisode = coordinator.previousEpisode {
            ReelAdjacentEpisodeCard(episode: prevEpisode, fallbackCoverURL: coordinator.currentDramaCoverURL, size: size)
                .offset(y: -size.height + dragOffsetY)
        }
    }

    @ViewBuilder
    private func nextEpisodeLayer(size: CGSize) -> some View {
        if dragOffsetY < 0, let nextEpisode = coordinator.nextEpisode {
            ReelAdjacentEpisodeCard(episode: nextEpisode, fallbackCoverURL: coordinator.currentDramaCoverURL, size: size)
                .offset(y: size.height + dragOffsetY)
        }
    }

    private func activeVideoLayer(size: CGSize) -> some View {
        ZStack {
            if let player = coordinator.activePlayer {
                ReelPlayerRepresentable(player: player) { coordinator.markFirstFrameRendered() }
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }

            if coordinator.playbackError != nil && !coordinator.hasRenderedFirstFrame {
                ReelPosterArtworkView(dramaId: activeDramaId, coverURL: activeCoverURL)
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .overlay(Color.black.opacity(0.5))
            } else if coordinator.playbackError == nil,
                      coordinator.isBuffering || !coordinator.hasRenderedFirstFrame {
                ReelBufferingOverlayView(dramaId: activeDramaId, coverURL: activeCoverURL, size: size)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .offset(y: dragOffsetY)
    }

    private func videoTapSurface(size: CGSize) -> some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .onTapGesture { handleVideoSurfaceTap() }
    }

    @ViewBuilder
    private var hudOverlayLayer: some View {
        if isHUDVisible {
            ReelHUDOverlayView(
                coordinator: coordinator,
                isLiked: $isLiked,
                isBookmarked: $isBookmarked,
                onToggleBookmark: { toggleBookmark() },
                onShowEpisodes: { showingEpisodeDrawer = true },
                onUserInteraction: { scheduleAutoHide() }
            )
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var streamErrorLayer: some View {
        if let errorMessage = coordinator.playbackError {
            ReelStreamErrorOverlay(
                errorMessage: errorMessage,
                hasNextEpisode: coordinator.hasNextEpisode,
                onRetry: { coordinator.retryCurrentEpisode(); scheduleAutoHide() },
                onNextEpisode: { coordinator.advanceToNextEpisode(); scheduleAutoHide() }
            )
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
    }

    // MARK: - Gestures & Tap Handling
    private func verticalPagingGesture(screenHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 15)
            .onChanged { handleDragChanged($0) }
            .onEnded { handleDragEnded($0, screenHeight: screenHeight) }
    }

    private func handleVideoSurfaceTap() {
        let now = Date()
        if now.timeIntervalSince(lastTapTime) < 0.28 {
            singleTapTask?.cancel()
            singleTapTask = nil
            lastTapTime = .distantPast
            triggerDoubleTapLike()
            return
        }

        lastTapTime = now
        singleTapTask?.cancel()
        singleTapTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            handleSingleTap()
        }
    }

    private func handleSingleTap() {
        guard isHUDVisible else { showHUD(autoHide: true); return }
        coordinator.togglePlayPause()
        withAnimation(.easeOut(duration: 0.18)) { showPlayPausePulse = true }
        if coordinator.isPlaying { scheduleAutoHide() } else { autoHideTask?.cancel() }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 550_000_000)
            withAnimation(.easeIn(duration: 0.22)) { showPlayPausePulse = false }
        }
    }

    private func handleDragChanged(_ value: DragGesture.Value) {
        guard !isPaging else { return }
        let vertical = value.translation.height
        guard abs(vertical) > abs(value.translation.width) else { return }
        let resistsPull = (vertical > 0 && !coordinator.hasPreviousEpisode)
            || (vertical < 0 && !coordinator.hasNextEpisode)
        dragOffsetY = resistsPull ? (vertical * 0.25) : vertical
    }

    private func handleDragEnded(_ value: DragGesture.Value, screenHeight: CGFloat) {
        guard !isPaging else { return }
        let vertical = value.translation.height
        let velocity = value.predictedEndTranslation.height - vertical

        if (vertical < -65 || velocity < -180) && coordinator.hasNextEpisode {
            completePageTransition(targetOffset: -screenHeight, advanceForward: true)
        } else if (vertical > 65 || velocity > 180) && coordinator.hasPreviousEpisode {
            completePageTransition(targetOffset: screenHeight, advanceForward: false)
        } else {
            withAnimation(ReelTheme.butterSpring) { dragOffsetY = 0 }
        }
    }

    private func completePageTransition(targetOffset: CGFloat, advanceForward: Bool) {
        isPaging = true
        withAnimation(ReelTheme.butterSpring) { dragOffsetY = targetOffset }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 220_000_000)
            if advanceForward { coordinator.advanceToNextEpisode() } else { coordinator.returnToPreviousEpisode() }
            dragOffsetY = 0
            isPaging = false
            scheduleAutoHide()
        }
    }

    // MARK: - Lifecycle, Bookmarks & Persistence
    private func handleOnAppear() {
        showHUD(autoHide: false)
        attachProgressObserver()
        syncBookmarkState()
        if coordinator.currentEpisodes.isEmpty {
            loadInitialEpisodes()
        } else {
            coordinator.resume()
            scheduleAutoHide()
        }
    }

    private func handleOnDisappear() {
        coordinator.pause()
        autoHideTask?.cancel()
        singleTapTask?.cancel()
    }

    private func showHUD(autoHide: Bool) {
        withAnimation(ReelTheme.butterSpring) {
            isHUDVisible = true
            AppNavigationCoordinator.shared.isPlayerHUDVisible = true
        }
        if autoHide { scheduleAutoHide() }
    }

    private func scheduleAutoHide() {
        autoHideTask?.cancel()
        guard coordinator.isPlaying else { return }
        autoHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled, coordinator.isPlaying else { return }
            withAnimation(.easeInOut(duration: 0.28)) {
                isHUDVisible = false
                AppNavigationCoordinator.shared.isPlayerHUDVisible = false
            }
        }
    }

    private func triggerDoubleTapLike() {
        isLiked = true
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        withAnimation(ReelTheme.butterSpring) { showHeartAnimation = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeOut(duration: 0.2)) { showHeartAnimation = false }
        }
    }

    private func toggleBookmark() {
        let dramaId = activeDramaId
        guard !dramaId.isEmpty else { return }
        if let updated = try? DramaRepository.shared.toggleBookmark(dramaId: dramaId) {
            isBookmarked = updated
        }
    }

    private func syncBookmarkState() {
        let dramaId = activeDramaId
        guard !dramaId.isEmpty else { isBookmarked = false; return }
        isBookmarked = (try? DramaRepository.shared.fetchDrama(id: dramaId)?.isBookmarked) ?? false
    }

    private func attachProgressObserver() {
        coordinator.onProgressUpdate = { episode, playhead, duration in
            Task { @MainActor in
                let progress = PlaybackProgress(
                    dramaId: episode.dramaId,
                    lastEpisodeId: episode.id,
                    lastEpisodeNumber: episode.episodeNumber,
                    playheadSeconds: playhead,
                    durationSeconds: duration,
                    isCompleted: duration > 0 && playhead >= (duration - 1.0)
                )
                try? DramaRepository.shared.upsertPlaybackProgress(progress)
            }
        }
    }

    private func loadInitialEpisodes() {
        Task { @MainActor in
            attachProgressObserver()
            guard coordinator.currentEpisodes.isEmpty else { return }
            let fallbackItem = CuratedDramaCatalog.shared.defaultCatalogItems.first
            guard let drama = (try? await CuratedDramaCatalog.shared.getFeaturedDrama()) ?? fallbackItem?.drama else { return }
            let episodes = (try? await CuratedDramaCatalog.shared.getEpisodes(dramaId: drama.id)) ?? fallbackItem?.episodes ?? []
            coordinator.loadEpisodes(episodes, dramaTitle: drama.title, coverURL: drama.coverURL, startingAt: 0)
            syncBookmarkState()
            scheduleAutoHide()
        }
    }

    private var activeDramaId: String {
        coordinator.currentEpisode?.dramaId ?? CuratedDramaCatalog.shared.defaultCatalogItems.first?.drama.id ?? ""
    }

    private var activeCoverURL: URL? {
        coordinator.currentEpisode?.thumbnailURL
            ?? coordinator.currentDramaCoverURL
            ?? CuratedDramaCatalog.shared.defaultCatalogItems.first?.drama.coverURL
    }

    private var episodeDrawerSheet: some View {
        EpisodeDrawerSheet(
            episodes: coordinator.currentEpisodes,
            currentEpisodeNumber: coordinator.currentEpisode?.episodeNumber ?? 1,
            dramaTitle: coordinator.currentDramaTitle,
            dramaId: activeDramaId,
            coverURL: activeCoverURL,
            onSelectEpisode: { selected in
                showingEpisodeDrawer = false
                let targetIdx = coordinator.currentEpisodes.firstIndex(where: { $0.id == selected.id })
                    ?? max(0, selected.episodeNumber - 1)
                coordinator.loadEpisodes(
                    coordinator.currentEpisodes,
                    dramaTitle: coordinator.currentDramaTitle,
                    coverURL: coordinator.currentDramaCoverURL,
                    startingAt: targetIdx
                )
                showHUD(autoHide: true)
            }
        )
        #if os(iOS)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #endif
    }
}
