import SwiftUI
import ReelCore
import ReelDatabase
import ReelEngine

/// Flagship StoryReels x Apple TV+ Discover tab.
/// Features a custom header, swipeable Hero Spotlight Carousel, Continue Watching rail,
/// in-place category filter pills, 2-column vertical poster grid, and pull-to-refresh.
@MainActor
public struct ExploreView: View {
    @State private var allDramas: [Drama] = []
    @State private var continueWatching: [ContinueWatchingItem] = []
    @State private var selectedGenre: String = "All"
    @State private var isSearchExpanded: Bool = false
    @State private var searchText: String = ""
    @State private var isRefreshing: Bool = false
    @State private var detailDrama: Drama?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            headerBar

            if isSearchExpanded {
                searchBar
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            mainScrollBody
        }
        .background(ReelTheme.pureBlack)
        .task { await reloadAll() }
        .onAppear { loadContinueWatching() }
        .onReceive(NotificationCenter.default.publisher(for: .dramaCatalogDidUpdate)) { _ in
            Task { await reloadAll() }
        }
        .sheet(item: $detailDrama) { drama in
            detailSheet(for: drama)
        }
    }

    private var mainScrollBody: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                if !trimmedSearchText.isEmpty {
                    ExploreSearchResultsView(
                        searchText: trimmedSearchText,
                        allDramas: allDramas,
                        onSelectDrama: { detailDrama = $0 },
                        onSelectEpisode: { playSearchedEpisode($0) }
                    )
                } else {
                    discoverContent
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .refreshable {
            await handlePullToRefresh()
        }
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
                Task { await reloadAll() }
            }
        )
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Text("YKReels")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(ReelTheme.textPrimary)

                Circle()
                    .fill(ReelTheme.sakuraPink)
                    .frame(width: 7, height: 7)
                    .offset(y: -5)
            }

            liveStatusPill

            Spacer()

            Button(action: toggleSearchBar) {
                Image(systemName: isSearchExpanded ? "xmark" : "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isSearchExpanded ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var liveStatusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isRefreshing ? ReelTheme.sakuraMist : ReelTheme.sakuraPink)
                .frame(width: 6, height: 6)

            Text(isRefreshing ? "Syncing" : "Live")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(ReelTheme.textSecondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundColor(ReelTheme.textSecondary)

            TextField("Search series, genres, episodes...", text: $searchText)
                .font(.subheadline)
                .foregroundColor(ReelTheme.textPrimary)

            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(ReelTheme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var discoverContent: some View {
        if !spotlightDramas.isEmpty {
            HeroSpotlightCarousel(
                dramas: spotlightDramas,
                onWatchNow: { watchDramaNow($0) },
                onOpenDetails: { detailDrama = $0 },
                onToggleBookmark: { toggleBookmark(for: $0) }
            )
        }

        if !continueWatching.isEmpty {
            ContinueWatchingRail(
                items: continueWatching,
                onResume: { resumeItem($0) }
            )
        }

        categoryFilterBar
        catalogGridSection
    }

    private var spotlightDramas: [Drama] {
        Array(allDramas.prefix(4))
    }

    private var availableGenres: [String] {
        var seen = Set<String>()
        var result: [String] = ["All"]
        for drama in allDramas {
            for genre in drama.genres where seen.insert(genre).inserted {
                result.append(genre)
            }
        }
        return result
    }

    private var filteredDramas: [Drama] {
        guard selectedGenre != "All" else { return allDramas }
        return allDramas.filter { $0.genres.contains(selectedGenre) }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableGenres, id: \.self) { genre in
                    genrePill(genre)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func genrePill(_ genre: String) -> some View {
        let isSelected = selectedGenre == genre
        return Button(action: {
            withAnimation(ReelTheme.fastSpring) { selectedGenre = genre }
        }) {
            Text(genre)
                .font(.caption.weight(isSelected ? .bold : .semibold))
                .foregroundColor(isSelected ? .black : ReelTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? AnyShapeStyle(ReelTheme.sakuraPink) : AnyShapeStyle(.ultraThinMaterial))
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        isSelected ? Color.clear : ReelTheme.glassBorder,
                        lineWidth: 0.5
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private var catalogGridSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(selectedGenre == "All" ? "All Series" : selectedGenre)
                    .font(.headline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)

                Spacer()

                Text("\(filteredDramas.count) titles")
                    .font(.caption.weight(.medium))
                    .foregroundColor(ReelTheme.textSecondary)
            }
            .padding(.horizontal, 16)

            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(filteredDramas) { drama in
                    DramaPosterCard(drama: drama) {
                        detailDrama = drama
                    }
                }
            }
            .padding(.horizontal, 16)
            .animation(ReelTheme.fastSpring, value: selectedGenre)
        }
    }

    private func toggleSearchBar() {
        withAnimation(ReelTheme.butterSpring) {
            isSearchExpanded.toggle()
            if !isSearchExpanded { searchText = "" }
        }
    }

    private func reloadAll() async {
        let loaded = (try? await CuratedDramaCatalog.shared.getAllDramas()) ?? []
        allDramas = loaded
        if selectedGenre != "All" && !availableGenres.contains(selectedGenre) {
            selectedGenre = "All"
        }
        loadContinueWatching()
    }

    private func loadContinueWatching() {
        let records = (try? DramaRepository.shared.fetchAllPlaybackProgress()) ?? []
        let dramaLookup = Dictionary(uniqueKeysWithValues: allDramas.map { ($0.id, $0) })
        continueWatching = records.compactMap { progress in
            let drama = dramaLookup[progress.dramaId] ?? (try? DramaRepository.shared.fetchDrama(id: progress.dramaId))
            guard let resolved = drama else { return nil }
            return ContinueWatchingItem(drama: resolved, progress: progress)
        }
    }

    private func handlePullToRefresh() async {
        isRefreshing = true
        await CuratedDramaCatalog.shared.syncFromRemote(force: true)
        await reloadAll()
        isRefreshing = false
    }

    private func watchDramaNow(_ drama: Drama) {
        Task {
            let episodes = (try? await CuratedDramaCatalog.shared.getEpisodes(dramaId: drama.id)) ?? []
            guard !episodes.isEmpty else { return }
            let progress = try? DramaRepository.shared.fetchPlaybackProgress(dramaId: drama.id)
            let startIdx = progress.flatMap { prog in
                episodes.firstIndex(where: { $0.episodeNumber == prog.lastEpisodeNumber })
            } ?? 0
            let seek = (progress?.isCompleted == true) ? 0.0 : (progress?.playheadSeconds ?? 0.0)
            AppNavigationCoordinator.shared.playDrama(drama, episodes: episodes, startingAt: startIdx, initialSeek: seek)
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

    private func playSearchedEpisode(_ episode: Episode) {
        Task {
            guard let drama = try? await CuratedDramaCatalog.shared.getDrama(id: episode.dramaId) else { return }
            let episodes = (try? await CuratedDramaCatalog.shared.getEpisodes(dramaId: episode.dramaId)) ?? [episode]
            let idx = episodes.firstIndex(where: { $0.id == episode.id }) ?? max(0, episode.episodeNumber - 1)
            AppNavigationCoordinator.shared.playDrama(drama, episodes: episodes, startingAt: idx)
        }
    }

    private func toggleBookmark(for drama: Drama) {
        _ = try? DramaRepository.shared.toggleBookmark(dramaId: drama.id)
        Task { await reloadAll() }
    }
}
