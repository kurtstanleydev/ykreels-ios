import SwiftUI
import ReelCore

#if canImport(UIKit)
import UIKit
#endif

/// Flagship Apple TV+ style swipeable Hero Spotlight Carousel for top series.
/// Displays full-bleed real keyframe artwork, deep bottom vignette, genre tags,
/// episode badge, "Watch Now" Sakura Pink capsule CTA, and Bookmark button.
@MainActor
public struct HeroSpotlightCarousel: View {
    public let dramas: [Drama]
    public let onWatchNow: (Drama) -> Void
    public let onOpenDetails: (Drama) -> Void
    public let onToggleBookmark: (Drama) -> Void

    @State private var currentIndex: Int = 0

    public init(
        dramas: [Drama],
        onWatchNow: @escaping (Drama) -> Void,
        onOpenDetails: @escaping (Drama) -> Void,
        onToggleBookmark: @escaping (Drama) -> Void
    ) {
        self.dramas = dramas
        self.onWatchNow = onWatchNow
        self.onOpenDetails = onOpenDetails
        self.onToggleBookmark = onToggleBookmark
    }

    public var body: some View {
        VStack(spacing: 12) {
            carouselPager
            if dramas.count > 1 {
                pageIndicator
            }
        }
    }

    private var carouselPager: some View {
        TabView(selection: $currentIndex) {
            ForEach(Array(dramas.enumerated()), id: \.element.id) { index, drama in
                heroCard(for: drama)
                    .padding(.horizontal, 16)
                    .tag(index)
            }
        }
        .frame(height: 360)
        #if os(iOS)
        .tabViewStyle(.page(indexDisplayMode: .never))
        #endif
    }

    private func heroCard(for drama: Drama) -> some View {
        ZStack(alignment: .bottomLeading) {
            DramaCoverImage(drama: drama, cornerRadius: ReelTheme.cornerRadiusLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            heroVignette

            heroContent(for: drama)
        }
        .contentShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusLarge, style: .continuous))
        .onTapGesture { onOpenDetails(drama) }
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusLarge, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusLarge, style: .continuous)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
    }

    private var heroVignette: some View {
        LinearGradient(
            stops: [
                .init(color: Color.black.opacity(0.15), location: 0.0),
                .init(color: Color.clear, location: 0.25),
                .init(color: Color.black.opacity(0.45), location: 0.55),
                .init(color: Color.black.opacity(0.95), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func heroContent(for drama: Drama) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            heroTopBadges(for: drama)

            Text(drama.title)
                .font(.title2.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(2)

            if !drama.genres.isEmpty {
                genreTagRow(genres: Array(drama.genres.prefix(3)))
            }

            heroActionRow(for: drama)
                .padding(.top, 2)
        }
        .padding(18)
    }

    private func heroTopBadges(for drama: Drama) -> some View {
        let epText = drama.totalEpisodes == 1 ? "1 Episode" : "\(drama.totalEpisodes) Episodes"
        return HStack(spacing: 8) {
            Text("SPOTLIGHT")
                .font(.system(size: 10, weight: .heavy))
                .tracking(1.3)
                .foregroundColor(ReelTheme.sakuraPink)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5))

            Text(epText)
                .font(.caption2.weight(.semibold))
                .foregroundColor(ReelTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))

            Spacer()
        }
    }

    private func genreTagRow(genres: [String]) -> some View {
        HStack(spacing: 6) {
            ForEach(genres, id: \.self) { genre in
                Text(genre)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(ReelTheme.sakuraMist)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
            }
        }
    }

    private func heroActionRow(for drama: Drama) -> some View {
        HStack(spacing: 10) {
            watchNowButton(for: drama)
            bookmarkButton(for: drama)
            Spacer()
        }
    }

    private func watchNowButton(for drama: Drama) -> some View {
        Button(action: {
            triggerLightHaptic()
            onWatchNow(drama)
        }) {
            HStack(spacing: 7) {
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("Watch Now")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundColor(.black)
            .padding(.horizontal, 20)
            .padding(.vertical, 11)
            .background(ReelTheme.sakuraPink)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func bookmarkButton(for drama: Drama) -> some View {
        Button(action: {
            triggerLightHaptic()
            onToggleBookmark(drama)
        }) {
            Image(systemName: drama.isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(drama.isBookmarked ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
                .frame(width: 42, height: 42)
                .background(.ultraThinMaterial)
                .clipShape(Circle())
                .overlay(
                    Circle().strokeBorder(
                        drama.isBookmarked ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                        lineWidth: 0.5
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private var pageIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<dramas.count, id: \.self) { idx in
                Capsule()
                    .fill(idx == currentIndex ? ReelTheme.sakuraPink : Color.white.opacity(0.24))
                    .frame(width: idx == currentIndex ? 20 : 6, height: 5)
                    .animation(ReelTheme.fastSpring, value: currentIndex)
            }
        }
    }

    private func triggerLightHaptic() {
        #if os(iOS) && canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}
