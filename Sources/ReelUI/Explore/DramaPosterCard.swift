import SwiftUI
import ReelCore

/// StoryReels-grade 2:3 vertical poster card for the Discover grid and search results.
/// Displays full-bleed real keyframe cover art, bottom gradient scrim, episode count pill,
/// bookmark badge, and crisp 2-line title + genre caption.
@MainActor
public struct DramaPosterCard: View {
    public let drama: Drama
    public let onTap: () -> Void

    public init(drama: Drama, onTap: @escaping () -> Void) {
        self.drama = drama
        self.onTap = onTap
    }

    public var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                posterArtwork
                captionBlock
            }
        }
        .buttonStyle(.plain)
    }

    private var posterArtwork: some View {
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay(posterLayers)
            .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                    .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
            )
    }

    private var posterLayers: some View {
        ZStack {
            DramaCoverImage(drama: drama, cornerRadius: ReelTheme.cornerRadiusMedium)

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.18), Color.black.opacity(0.86)],
                startPoint: .center,
                endPoint: .bottom
            )

            overlayBadges
        }
    }

    private var overlayBadges: some View {
        VStack {
            HStack {
                Spacer()
                if drama.isBookmarked {
                    bookmarkBadge
                }
            }

            Spacer()

            HStack {
                episodePill
                Spacer()
            }
        }
        .padding(9)
    }

    private var bookmarkBadge: some View {
        Image(systemName: "bookmark.fill")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(ReelTheme.sakuraPink)
            .frame(width: 26, height: 26)
            .background(.ultraThinMaterial)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
    }

    private var episodePill: some View {
        let label = drama.totalEpisodes == 1 ? "1 Ep" : "\(drama.totalEpisodes) Eps"
        return Text(label)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(ReelTheme.sakuraMist)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
    }

    private var captionBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(drama.title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(drama.genres.prefix(2).joined(separator: " • "))
                .font(.caption)
                .foregroundColor(ReelTheme.textSecondary)
                .lineLimit(1)
        }
    }
}
