import SwiftUI
import ReelCore
import ReelDatabase
import ReelEngine

#if canImport(UIKit)
import UIKit
#endif

/// Flagship Apple TV+ glassmorphic Drama Detail Sheet.
/// Presents full keyframe cover header, genres, release year, synopsis, My List bookmark
/// persistence, primary Watch / Resume CTA, and full interactive episode list.
@MainActor
public struct DramaDetailSheet: View {
    public let drama: Drama
    public let onPlayEpisode: (Drama, [Episode], Int, Double) -> Void
    public let onBookmarkChanged: ((Drama, Bool) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var episodes: [Episode] = []
    @State private var progress: PlaybackProgress?
    @State private var isBookmarked: Bool
    @State private var isLoading: Bool = true

    public init(
        drama: Drama,
        onPlayEpisode: @escaping (Drama, [Episode], Int, Double) -> Void,
        onBookmarkChanged: ((Drama, Bool) -> Void)? = nil
    ) {
        self.drama = drama
        self.onPlayEpisode = onPlayEpisode
        self.onBookmarkChanged = onBookmarkChanged
        _isBookmarked = State(initialValue: drama.isBookmarked)
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            ReelTheme.pureBlack.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    heroHeader
                    actionBar
                    synopsisBlock
                    episodesSection
                }
                .padding(.bottom, 36)
            }

            closeButton
        }
        .preferredColorScheme(.dark)
        .task { await loadDetailState() }
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        #endif
    }

    private var heroHeader: some View {
        ZStack(alignment: .bottomLeading) {
            DramaCoverImage(drama: drama, cornerRadius: 0)
                .frame(maxWidth: .infinity)
                .frame(height: 310)

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.25), location: 0.0),
                    .init(color: Color.clear, location: 0.35),
                    .init(color: Color.black.opacity(0.75), location: 0.72),
                    .init(color: ReelTheme.pureBlack, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            headerMetadata
        }
        .frame(height: 310)
    }

    private var headerMetadata: some View {
        let epCount = max(drama.totalEpisodes, episodes.count)
        let epLabel = epCount == 1 ? "1 Episode" : "\(epCount) Episodes"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("\(drama.releaseYear)")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ReelTheme.sakuraMist)

                Text(epLabel)
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
            }

            Text(drama.title)
                .font(.title2.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            if !drama.genres.isEmpty {
                genrePills
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private var genrePills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(drama.genres, id: \.self) { genre in
                    Text(genre)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(ReelTheme.sakuraMist)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            primaryPlayButton
            bookmarkToggleButton
        }
        .padding(.horizontal, 18)
    }

    private var primaryPlayButton: some View {
        Button(action: playPrimaryEpisode) {
            HStack(spacing: 8) {
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .bold))
                Text(primaryButtonTitle)
                    .font(.subheadline.weight(.bold))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(ReelTheme.sakuraPink)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(episodes.isEmpty)
    }

    private var bookmarkToggleButton: some View {
        Button(action: toggleBookmark) {
            HStack(spacing: 6) {
                Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 14, weight: .semibold))
                Text(isBookmarked ? "Saved" : "My List")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundColor(isBookmarked ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(
                    isBookmarked ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                    lineWidth: 0.5
                )
            )
        }
        .buttonStyle(.plain)
    }

    private var primaryButtonTitle: String {
        if let progress, progress.lastEpisodeNumber > 1 || progress.playheadSeconds > 2.0 {
            return "Resume Ep \(progress.lastEpisodeNumber)"
        }
        return "Watch Ep 1"
    }

    private var synopsisBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(drama.synopsis)
                .font(.subheadline)
                .foregroundColor(ReelTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if !drama.cast.isEmpty {
                Text("Cast: \(drama.cast.joined(separator: ", "))")
                    .font(.caption)
                    .foregroundColor(ReelTheme.textTertiary)
            }
        }
        .padding(.horizontal, 18)
    }

    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Episodes")
                    .font(.headline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)

                Spacer()

                Text("\(episodes.count) Unlocked")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ReelTheme.sakuraPink)
            }
            .padding(.horizontal, 18)

            if isLoading {
                ProgressView()
                    .tint(ReelTheme.sakuraPink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(Array(episodes.enumerated()), id: \.element.id) { index, episode in
                        episodeRow(episode: episode, index: index)
                    }
                }
                .padding(.horizontal, 18)
            }
        }
    }

    private func episodeRow(episode: Episode, index: Int) -> some View {
        let isCurrent = progress?.lastEpisodeId == episode.id || progress?.lastEpisodeNumber == episode.episodeNumber
        let isWatched = (progress?.lastEpisodeNumber ?? 0) > episode.episodeNumber
        let seekTarget = isCurrent ? (progress?.playheadSeconds ?? 0) : 0
        return Button(action: { launchEpisode(at: index, seek: seekTarget) }) {
            episodeRowContent(episode: episode, isCurrent: isCurrent, isWatched: isWatched)
        }
        .buttonStyle(.plain)
    }

    private func episodeRowContent(episode: Episode, isCurrent: Bool, isWatched: Bool) -> some View {
        HStack(spacing: 12) {
            episodeBadge(number: episode.episodeNumber, isCurrent: isCurrent, isWatched: isWatched)

            VStack(alignment: .leading, spacing: 4) {
                Text(episode.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(ReelTheme.textPrimary)
                    .lineLimit(1)

                episodeSubtitle(episode: episode, isCurrent: isCurrent)
            }

            Spacer()

            Text(episode.formattedDuration)
                .font(.caption2.weight(.medium))
                .foregroundColor(ReelTheme.textTertiary)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 20))
                .foregroundColor(isCurrent ? ReelTheme.sakuraPink : ReelTheme.textSecondary)
        }
        .padding(12)
        .background(.thinMaterial)
        .background(Color.white.opacity(isCurrent ? 0.06 : 0.03))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                .strokeBorder(isCurrent ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder, lineWidth: 0.5)
        )
    }

    private func episodeBadge(number: Int, isCurrent: Bool, isWatched: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isCurrent ? ReelTheme.sakuraGlow : Color.white.opacity(0.07))
                .frame(width: 38, height: 38)

            if isWatched {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(ReelTheme.sakuraMist)
            } else {
                Text("\(number)")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(isCurrent ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
            }
        }
    }

    @ViewBuilder
    private func episodeSubtitle(episode: Episode, isCurrent: Bool) -> some View {
        if isCurrent, let progress {
            ProgressView(value: progress.progressRatio)
                .tint(ReelTheme.sakuraPink)
        } else if let synopsis = episode.synopsis, !synopsis.isEmpty {
            Text(synopsis)
                .font(.caption)
                .foregroundColor(ReelTheme.textSecondary)
                .lineLimit(1)
        }
    }

    private var closeButton: some View {
        Button(action: { dismiss() }) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 26))
                .symbolRenderingMode(.hierarchical)
                .foregroundColor(ReelTheme.textPrimary)
                .padding(16)
        }
        .buttonStyle(.plain)
    }

    private func loadDetailState() async {
        isLoading = true
        if let fresh = try? DramaRepository.shared.fetchDrama(id: drama.id) {
            isBookmarked = fresh.isBookmarked
        }
        progress = try? DramaRepository.shared.fetchPlaybackProgress(dramaId: drama.id)
        episodes = (try? await CuratedDramaCatalog.shared.getEpisodes(dramaId: drama.id)) ?? []
        isLoading = false
    }

    private func playPrimaryEpisode() {
        guard !episodes.isEmpty else { return }
        if let progress,
           let idx = episodes.firstIndex(where: { $0.episodeNumber == progress.lastEpisodeNumber }) {
            launchEpisode(at: idx, seek: progress.isCompleted ? 0 : progress.playheadSeconds)
            return
        }
        launchEpisode(at: 0, seek: 0)
    }

    private func launchEpisode(at index: Int, seek: Double) {
        triggerLightHaptic()
        dismiss()
        onPlayEpisode(drama, episodes, index, seek)
    }

    private func toggleBookmark() {
        triggerLightHaptic()
        if let updated = try? DramaRepository.shared.toggleBookmark(dramaId: drama.id) {
            withAnimation(ReelTheme.fastSpring) { isBookmarked = updated }
            onBookmarkChanged?(drama, updated)
        }
    }

    private func triggerLightHaptic() {
        #if os(iOS) && canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}
