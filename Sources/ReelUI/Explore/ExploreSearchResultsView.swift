import SwiftUI
import ReelCore
import ReelDatabase

/// Search results view for the Discover tab.
/// Displays matched series in the 2-column StoryReels poster grid and matched episodes
/// in sleek glass rows with instant playback handoff.
@MainActor
public struct ExploreSearchResultsView: View {
    public let searchText: String
    public let allDramas: [Drama]
    public let onSelectDrama: (Drama) -> Void
    public let onSelectEpisode: (Episode) -> Void

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    public init(
        searchText: String,
        allDramas: [Drama],
        onSelectDrama: @escaping (Drama) -> Void,
        onSelectEpisode: @escaping (Episode) -> Void
    ) {
        self.searchText = searchText
        self.allDramas = allDramas
        self.onSelectDrama = onSelectDrama
        self.onSelectEpisode = onSelectEpisode
    }

    public var body: some View {
        let matchedDramas = resolvedDramas
        let matchedEpisodes = resolvedEpisodes

        VStack(alignment: .leading, spacing: 22) {
            if matchedDramas.isEmpty && matchedEpisodes.isEmpty {
                emptyState
            } else {
                if !matchedDramas.isEmpty {
                    seriesGridSection(matchedDramas)
                }
                if !matchedEpisodes.isEmpty {
                    episodesListSection(matchedEpisodes)
                }
            }
        }
    }

    private var resolvedDramas: [Drama] {
        let dbResults = (try? DramaRepository.shared.searchDramas(query: searchText)) ?? []
        if !dbResults.isEmpty { return dbResults }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }
        return allDramas.filter { drama in
            drama.title.lowercased().contains(query)
                || drama.synopsis.lowercased().contains(query)
                || drama.genres.contains { $0.lowercased().contains(query) }
        }
    }

    private var resolvedEpisodes: [Episode] {
        (try? DramaRepository.shared.searchEpisodes(query: searchText, limit: 30)) ?? []
    }

    private func seriesGridSection(_ dramas: [Drama]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "Series", count: dramas.count)

            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(dramas) { drama in
                    DramaPosterCard(drama: drama) {
                        onSelectDrama(drama)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func episodesListSection(_ episodes: [Episode]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Episodes", count: episodes.count)

            LazyVStack(spacing: 10) {
                ForEach(episodes) { episode in
                    episodeRow(episode)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func episodeRow(_ episode: Episode) -> some View {
        Button(action: { onSelectEpisode(episode) }) {
            episodeRowContent(episode)
        }
        .buttonStyle(.plain)
    }

    private func episodeRowContent(_ episode: Episode) -> some View {
        HStack(spacing: 12) {
            Text("\(episode.episodeNumber)")
                .font(.subheadline.weight(.bold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 34, height: 34)
                .background(ReelTheme.sakuraGlow)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            episodeRowLabels(episode)

            Spacer()

            Text(episode.formattedDuration)
                .font(.caption2.weight(.medium))
                .foregroundColor(ReelTheme.textTertiary)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(ReelTheme.sakuraPink)
        }
        .padding(12)
        .background(.thinMaterial)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
    }

    private func episodeRowLabels(_ episode: Episode) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(episode.title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(1)

            if let synopsis = episode.synopsis, !synopsis.isEmpty {
                Text(synopsis)
                    .font(.caption)
                    .foregroundColor(ReelTheme.textSecondary)
                    .lineLimit(1)
            }
        }
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            Text("\(count)")
                .font(.caption.weight(.bold))
                .foregroundColor(ReelTheme.sakuraMist)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))

            Spacer()
        }
        .padding(.horizontal, 16)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink.opacity(0.8))

            Text("No matches for \"\(searchText)\"")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(ReelTheme.textPrimary)

            Text("Try another series title, genre, or episode number.")
                .font(.caption)
                .foregroundColor(ReelTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .padding(.horizontal, 24)
    }
}
