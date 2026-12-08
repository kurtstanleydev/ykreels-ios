import SwiftUI
import ReelCore

#if canImport(UIKit)
import UIKit
#endif

/// Right-edge vertical floating Apple glassmorphic action rail for the cinema player.
/// Guarantees 44x44pt minimum tap targets for Like, Save (SQLite persisted), and Episodes.
public struct ReelHUDActionRail: View {
    @Binding public var isLiked: Bool
    public let isBookmarked: Bool
    public let episodeCount: Int
    public let onToggleBookmark: () -> Void
    public let onShowEpisodes: () -> Void
    public let onUserInteraction: () -> Void

    public init(
        isLiked: Binding<Bool>,
        isBookmarked: Bool,
        episodeCount: Int,
        onToggleBookmark: @escaping () -> Void,
        onShowEpisodes: @escaping () -> Void,
        onUserInteraction: @escaping () -> Void
    ) {
        self._isLiked = isLiked
        self.isBookmarked = isBookmarked
        self.episodeCount = episodeCount
        self.onToggleBookmark = onToggleBookmark
        self.onShowEpisodes = onShowEpisodes
        self.onUserInteraction = onUserInteraction
    }

    public var body: some View {
        VStack(spacing: 12) {
            railButton(
                systemImage: isLiked ? "heart.fill" : "heart",
                label: isLiked ? "Liked" : "Like",
                isActive: isLiked,
                action: { isLiked.toggle() }
            )

            railButton(
                systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                label: isBookmarked ? "Saved" : "Save",
                isActive: isBookmarked,
                action: onToggleBookmark
            )

            episodesButton
        }
    }

    private var episodesButton: some View {
        Button(action: {
            triggerLightHaptic()
            onUserInteraction()
            onShowEpisodes()
        }) {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    glassIconCircle(systemImage: "list.bullet.rectangle.portrait", isActive: false)
                    if episodeCount > 0 {
                        episodeCountBadge
                    }
                }
                railLabel("Episodes", isActive: false)
            }
        }
        .buttonStyle(.plain)
    }

    private var episodeCountBadge: some View {
        Text("\(episodeCount)")
            .font(.system(size: 9, weight: .bold))
            .monospacedDigit()
            .foregroundColor(.black)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(ReelTheme.sakuraPink)
            .clipShape(Capsule())
            .offset(x: 4, y: -3)
    }

    private func railButton(
        systemImage: String,
        label: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: {
            triggerLightHaptic()
            onUserInteraction()
            action()
        }) {
            VStack(spacing: 4) {
                glassIconCircle(systemImage: systemImage, isActive: isActive)
                railLabel(label, isActive: isActive)
            }
        }
        .buttonStyle(.plain)
    }

    private func glassIconCircle(systemImage: String, isActive: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(isActive ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
            .frame(width: 44, height: 44)
            .background(.ultraThinMaterial)
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(
                    isActive ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                    lineWidth: 0.5
                )
            )
            .shadow(color: Color.black.opacity(0.45), radius: 6, y: 2)
    }

    private func railLabel(_ title: String, isActive: Bool) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(isActive ? ReelTheme.sakuraMist : ReelTheme.textPrimary)
            .shadow(color: Color.black.opacity(0.75), radius: 2)
    }

    private func triggerLightHaptic() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}
