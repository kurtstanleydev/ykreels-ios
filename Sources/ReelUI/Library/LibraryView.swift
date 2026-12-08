import SwiftUI
import ReelCore
import ReelDatabase
import ReelEngine
import ReelDownload

/// Flagship Library tab powered by live SQLite data.
/// Displays Continue Watching, My List bookmarks, Live Drama Feed auto-update controls,
/// and the 250MB LRU video disk cache manager.
@MainActor
public struct LibraryView: View {
    @State private var continueWatching: [ContinueWatchingItem] = []
    @State private var bookmarkedDramas: [Drama] = []
    @State private var dramaCount: Int = 0
    @State private var episodeCount: Int = 0
    @State private var lastSyncedAt: Date?
    @State private var autoSyncEnabled: Bool = true
    @State private var isSyncing: Bool = false
    @State private var syncStatus: String = "Ready"
    @State private var cacheUsedMB: Double = 0.0
    @State private var showingClearCacheAlert: Bool = false
    @State private var detailDrama: Drama?

    private let cacheLimitMB: Double = 250.0

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            libraryScrollContent
        }
        .background(ReelTheme.pureBlack)
        .task { await loadLibraryState() }
        .onAppear { Task { await loadLibraryState() } }
        .onReceive(NotificationCenter.default.publisher(for: .dramaCatalogDidUpdate)) { _ in
            Task { await loadLibraryState() }
        }
        .sheet(item: $detailDrama) { drama in
            detailSheet(for: drama)
        }
        .alert("Clear Video Cache?", isPresented: $showingClearCacheAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { clearVideoCache() }
        } message: {
            Text("Removes cached video chunks from local storage.")
        }
    }

    private var libraryScrollContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                LibraryContinueWatchingSection(
                    items: continueWatching,
                    onResume: { resumeItem($0) },
                    onExplore: { AppNavigationCoordinator.shared.switchToDiscover() }
                )
                LibraryBookmarkedSection(dramas: bookmarkedDramas, onSelectDrama: { detailDrama = $0 })
                syncCardView
                LibraryStorageCacheCard(
                    cacheUsedMB: cacheUsedMB,
                    cacheLimitMB: cacheLimitMB,
                    onRequestClear: { showingClearCacheAlert = true }
                )
            }
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .refreshable { await loadLibraryState() }
    }

    private var syncCardView: some View {
        LibraryCatalogSyncCard(
            dramaCount: dramaCount,
            episodeCount: episodeCount,
            lastSyncedAt: lastSyncedAt,
            autoSyncEnabled: autoSyncBinding,
            isSyncing: isSyncing,
            syncStatus: syncStatus,
            onSyncNow: { triggerManualSync() }
        )
    }

    private func detailSheet(for drama: Drama) -> some View {
        DramaDetailSheet(
            drama: drama,
            onPlayEpisode: { selectedDrama, episodes, index, seek in
                AppNavigationCoordinator.shared.playDrama(
                    selectedDrama,
                    episodes: episodes,
                    startingAt: index,
                    initialSeek: seek
                )
            },
            onBookmarkChanged: { _, _ in
                Task { await loadLibraryState() }
            }
        )
    }

    private func clearVideoCache() {
        try? EpisodeDownloadManager.shared.clearAllCache()
        cacheUsedMB = EpisodeDownloadManager.shared.calculateTotalCacheSizeMB()
    }

    private var headerBar: some View {
        HStack {
            Text("Library")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundColor(ReelTheme.textPrimary)

            Spacer()

            Text("\(dramaCount) Series")
                .font(.caption.weight(.bold))
                .foregroundColor(ReelTheme.sakuraMist)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var autoSyncBinding: Binding<Bool> {
        Binding(
            get: { autoSyncEnabled },
            set: { newValue in
                autoSyncEnabled = newValue
                Task { await RemoteCatalogSyncService.shared.setAutoSyncEnabled(newValue) }
            }
        )
    }

    private func loadLibraryState() async {
        cacheUsedMB = EpisodeDownloadManager.shared.calculateTotalCacheSizeMB()
        dramaCount = (try? DramaRepository.shared.fetchTotalDramaCount()) ?? 0
        episodeCount = (try? DramaRepository.shared.fetchTotalEpisodeCount()) ?? 0
        bookmarkedDramas = (try? DramaRepository.shared.fetchBookmarkedDramas()) ?? []
        loadContinueWatching()
        autoSyncEnabled = await RemoteCatalogSyncService.shared.isAutoSyncEnabled()
        lastSyncedAt = await RemoteCatalogSyncService.shared.getLastSyncedAt()
    }

    private func loadContinueWatching() {
        let records = (try? DramaRepository.shared.fetchAllPlaybackProgress()) ?? []
        continueWatching = records.compactMap { progress in
            guard let drama = try? DramaRepository.shared.fetchDrama(id: progress.dramaId) else { return nil }
            return ContinueWatchingItem(drama: drama, progress: progress)
        }
    }

    private func resumeItem(_ item: ContinueWatchingItem) {
        Task {
            let episodes = (try? await CuratedDramaCatalog.shared.getEpisodes(dramaId: item.drama.id)) ?? []
            guard !episodes.isEmpty else { return }
            let idx = episodes.firstIndex(where: { $0.episodeNumber == item.progress.lastEpisodeNumber }) ?? 0
            let seek = item.progress.isCompleted ? 0.0 : item.progress.playheadSeconds
            AppNavigationCoordinator.shared.playDrama(item.drama, episodes: episodes, startingAt: idx, initialSeek: seek)
        }
    }

    private func triggerManualSync() {
        guard !isSyncing else { return }
        isSyncing = true
        syncStatus = "Checking feed..."
        Task {
            let result = await CuratedDramaCatalog.shared.syncFromRemote(force: true)
            applySyncStatus(result)
            await loadLibraryState()
            isSyncing = false
        }
    }

    private func applySyncStatus(_ result: CatalogSyncResult) {
        switch result {
        case .updated(let dramas, let episodes):
            syncStatus = "Updated \(dramas) series (\(episodes) eps)"
        case .notModified:
            syncStatus = "Up to date"
        case .failed(let reason):
            syncStatus = "Sync error: \(reason)"
        }
    }
}
