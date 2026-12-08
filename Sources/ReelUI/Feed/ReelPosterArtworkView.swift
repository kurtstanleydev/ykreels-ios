import SwiftUI
import ReelCore

#if canImport(UIKit)
import UIKit
#endif

/// Zero-latency drama artwork loader for the cinema player.
/// Checks bundled Asset Catalog keyframes first (0ms), then remote thumbnail URLs,
/// and falls back to an atmospheric dark surface so the screen is never stark black.
public struct ReelPosterArtworkView: View {
    public let dramaId: String
    public let coverURL: URL?

    public init(dramaId: String, coverURL: URL?) {
        self.dramaId = dramaId
        self.coverURL = coverURL
    }

    public var body: some View {
        #if os(iOS)
        if !dramaId.isEmpty, let bundled = UIImage(named: dramaId, in: .main, with: nil) {
            Image(uiImage: bundled)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            remoteOrFallbackArtwork
        }
        #else
        remoteOrFallbackArtwork
        #endif
    }

    @ViewBuilder
    private var remoteOrFallbackArtwork: some View {
        if let url = coverURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    fallbackBackdrop
                }
            }
        } else {
            fallbackBackdrop
        }
    }

    private var fallbackBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.14), ReelTheme.surfaceDark, ReelTheme.pureBlack],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(ReelTheme.sakuraGlow)
                .frame(width: 220, height: 220)
                .blur(radius: 60)
        }
    }
}

/// Full-bleed keyframe poster cover paired with a glassmorphic buffering pill.
public struct ReelBufferingOverlayView: View {
    public let dramaId: String
    public let coverURL: URL?
    public let size: CGSize

    public init(dramaId: String, coverURL: URL?, size: CGSize) {
        self.dramaId = dramaId
        self.coverURL = coverURL
        self.size = size
    }

    public var body: some View {
        ZStack {
            ReelPosterArtworkView(dramaId: dramaId, coverURL: coverURL)
                .frame(width: size.width, height: size.height)
                .clipped()

            Color.black.opacity(0.28)

            HStack(spacing: 10) {
                ProgressView()
                    .tint(ReelTheme.sakuraPink)
                    .scaleEffect(0.95)

                Text("Loading reel")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ReelTheme.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.45), radius: 10, y: 4)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }
}

/// Interactive previous/next episode peek card rendered during vertical swipe gestures.
public struct ReelAdjacentEpisodeCard: View {
    public let episode: Episode
    public let fallbackCoverURL: URL?
    public let size: CGSize

    public init(episode: Episode, fallbackCoverURL: URL?, size: CGSize) {
        self.episode = episode
        self.fallbackCoverURL = fallbackCoverURL
        self.size = size
    }

    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            ReelTheme.pureBlack

            ReelPosterArtworkView(
                dramaId: episode.dramaId,
                coverURL: episode.thumbnailURL ?? fallbackCoverURL
            )
            .frame(width: size.width, height: size.height)
            .clipped()

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.84)],
                startPoint: .center,
                endPoint: .bottom
            )

            episodeMetadata
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private var episodeMetadata: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Ep \(episode.episodeNumber)")
                .font(.caption.weight(.bold))
                .foregroundColor(ReelTheme.sakuraPink)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5))

            Text(episode.title)
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 124)
    }
}
