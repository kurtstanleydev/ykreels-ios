import SwiftUI
import ReelCore

/// Apple glassmorphic bottom sheet presenting all episodes for the active drama
/// in a clean vertical list with duration timecodes and an active Playing indicator.
@MainActor
public struct EpisodeDrawerSheet: View {
    public let episodes: [Episode]
    public let currentEpisodeNumber: Int
    public let dramaTitle: String
    public let dramaId: String
    public let coverURL: URL?
    public let onSelectEpisode: (Episode) -> Void

    @Environment(\.dismiss) private var dismiss

    public init(
        episodes: [Episode],
        currentEpisodeNumber: Int,
        dramaTitle: String = "",
        dramaId: String = "",
        coverURL: URL? = nil,
        onSelectEpisode: @escaping (Episode) -> Void
    ) {
        self.episodes = episodes
        self.currentEpisodeNumber = currentEpisodeNumber
        self.dramaTitle = dramaTitle
        self.dramaId = dramaId
        self.coverURL = coverURL
        self.onSelectEpisode = onSelectEpisode
    }

    public var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        seriesHeader
                        episodeList
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .background(ReelTheme.pureBlack)
                .onAppear {
                    proxy.scrollTo(currentEpisodeNumber, anchor: .center)
                }
            }
            .navigationTitle("Episodes")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(ReelTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var seriesHeader: some View {
        HStack(spacing: 14) {
            ReelPosterArtworkView(
                dramaId: resolvedDramaId,
                coverURL: coverURL ?? episodes.first?.thumbnailURL
            )
            .frame(width: 56, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusSmall))
            .overlay(
                RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusSmall)
                    .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(dramaTitle.isEmpty ? "Current Series" : dramaTitle)
                    .font(.headline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text("\(episodes.count) \(episodes.count == 1 ? "Episode" : "Episodes")")
                        .font(.caption.weight(.bold))
                        .foregroundColor(ReelTheme.sakuraPink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(ReelTheme.sakuraGlow)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5))

                    Text("All Unlocked")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(ReelTheme.textSecondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.thinMaterial)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
    }

    private var episodeList: some View {
        LazyVStack(spacing: 10) {
            ForEach(episodes) { episode in
                Button(action: { onSelectEpisode(episode) }) {
                    episodeRow(episode)
                }
                .buttonStyle(.plain)
                .id(episode.episodeNumber)
            }
        }
    }

    private func episodeRow(_ episode: Episode) -> some View {
        let isActive = episode.episodeNumber == currentEpisodeNumber
        return HStack(spacing: 12) {
            episodeNumberBadge(episode.episodeNumber, isActive: isActive)

            VStack(alignment: .leading, spacing: 3) {
                Text(episode.title)
                    .font(.subheadline.weight(isActive ? .bold : .semibold))
                    .foregroundColor(ReelTheme.textPrimary)
                    .lineLimit(1)

                Text(ReelScrubberView.formatTimecode(episode.durationSeconds))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundColor(ReelTheme.textSecondary)
            }

            Spacer(minLength: 8)

            if isActive {
                playingIndicator
            } else {
                Image(systemName: "play.circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(ReelTheme.textTertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isActive ? ReelTheme.sakuraGlow : Color.white.opacity(0.05))
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium)
                .strokeBorder(
                    isActive ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                    lineWidth: isActive ? 1.0 : 0.5
                )
        )
    }

    private func episodeNumberBadge(_ number: Int, isActive: Bool) -> some View {
        Text(String(format: "%02d", number))
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
            .foregroundColor(isActive ? .black : ReelTheme.textPrimary)
            .frame(width: 38, height: 38)
            .background(isActive ? ReelTheme.sakuraPink : Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusSmall))
    }

    private var playingIndicator: some View {
        HStack(spacing: 5) {
            Image(systemName: "waveform")
                .font(.system(size: 11, weight: .bold))
            Text("Playing")
                .font(.caption2.weight(.bold))
        }
        .foregroundColor(ReelTheme.sakuraPink)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(ReelTheme.sakuraGlow)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5))
    }

    private var resolvedDramaId: String {
        dramaId.isEmpty ? (episodes.first?.dramaId ?? "") : dramaId
    }
}
