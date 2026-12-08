import SwiftUI
import ReelCore
import ReelPlayer

#if canImport(UIKit)
import UIKit
#endif

/// StoryReels-grade Apple Glassmorphic cinema HUD overlay.
/// Renders top/bottom gradient scrims, Dynamic Island-safe top bar, right-edge 44x44pt
/// floating action rail, high-signal bottom-left metadata, and Sakura Pink scrubber.
@MainActor
public struct ReelHUDOverlayView: View {
    @ObservedObject var coordinator: PlayerPoolCoordinator
    @Binding var isLiked: Bool
    @Binding var isBookmarked: Bool
    let onToggleBookmark: () -> Void
    let onShowEpisodes: () -> Void
    let onUserInteraction: () -> Void

    public init(
        coordinator: PlayerPoolCoordinator,
        isLiked: Binding<Bool>,
        isBookmarked: Binding<Bool>,
        onToggleBookmark: @escaping () -> Void = {},
        onShowEpisodes: @escaping () -> Void,
        onUserInteraction: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self._isLiked = isLiked
        self._isBookmarked = isBookmarked
        self.onToggleBookmark = onToggleBookmark
        self.onShowEpisodes = onShowEpisodes
        self.onUserInteraction = onUserInteraction
    }

    public var body: some View {
        ZStack {
            gradientScrims

            VStack(alignment: .leading, spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomSection
            }
        }
    }

    // MARK: - Edge Scrims
    private var gradientScrims: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Color.black.opacity(0.72), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 140)

            Spacer(minLength: 0)

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.86)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 250)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Top Safe Bar
    private var topBar: some View {
        HStack(alignment: .top, spacing: 10) {
            seriesHeaderPill
            Spacer(minLength: 8)
            topRightControls
        }
        .padding(.horizontal, 16)
        .padding(.top, topSafePadding)
    }

    private var seriesHeaderPill: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(coordinator.currentDramaTitle)
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(1)
                .shadow(color: Color.black.opacity(0.85), radius: 4, y: 1)

            if let current = coordinator.currentEpisode {
                episodeSelectorPill(currentEpisodeNumber: current.episodeNumber)
            }
        }
    }

    private func episodeSelectorPill(currentEpisodeNumber: Int) -> some View {
        Button(action: {
            triggerLightHaptic()
            onUserInteraction()
            onShowEpisodes()
        }) {
            HStack(spacing: 5) {
                Text("Ep \(currentEpisodeNumber) / \(max(1, coordinator.currentEpisodes.count))")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(ReelTheme.sakuraPink)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(ReelTheme.sakuraPink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }

    private var topRightControls: some View {
        HStack(spacing: 8) {
            speedPillButton
            muteToggleButton
        }
    }

    private var speedPillButton: some View {
        let isCustomSpeed = abs(coordinator.playbackRate - 1.0) > 0.01
        return Button(action: {
            triggerLightHaptic()
            onUserInteraction()
            coordinator.cyclePlaybackRate()
        }) {
            Text(formattedPlaybackRate)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundColor(isCustomSpeed ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        isCustomSpeed ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                        lineWidth: 0.5
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private var muteToggleButton: some View {
        Button(action: {
            triggerLightHaptic()
            onUserInteraction()
            coordinator.toggleMute()
        }) {
            Image(systemName: coordinator.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(coordinator.isMuted ? ReelTheme.sakuraPink : ReelTheme.textPrimary)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial)
                .clipShape(Circle())
                .overlay(
                    Circle().strokeBorder(
                        coordinator.isMuted ? ReelTheme.glassBorderHighlight : ReelTheme.glassBorder,
                        lineWidth: 0.5
                    )
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Metadata, Action Rail & Scrubber
    private var bottomSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .bottom, spacing: 14) {
                bottomLeftMetadata
                Spacer(minLength: 8)
                ReelHUDActionRail(
                    isLiked: $isLiked,
                    isBookmarked: isBookmarked,
                    episodeCount: coordinator.currentEpisodes.count,
                    onToggleBookmark: onToggleBookmark,
                    onShowEpisodes: onShowEpisodes,
                    onUserInteraction: onUserInteraction
                )
            }
            .padding(.horizontal, 16)

            ReelScrubberView(
                currentTime: coordinator.currentPlayhead,
                totalDuration: coordinator.totalDuration,
                onSeek: { coordinator.seek(to: $0) },
                onUserInteraction: onUserInteraction
            )
            .padding(.horizontal, 16)
        }
        .padding(.bottom, bottomSafeClearance)
    }

    private var bottomLeftMetadata: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let current = coordinator.currentEpisode {
                Text("EPISODE \(current.episodeNumber)")
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundColor(ReelTheme.sakuraPink)

                Text(current.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)
                    .lineLimit(2)
                    .shadow(color: Color.black.opacity(0.85), radius: 4, y: 1)

                if let synopsis = current.synopsis, !synopsis.isEmpty {
                    Text(synopsis)
                        .font(.caption)
                        .foregroundColor(ReelTheme.textSecondary)
                        .lineLimit(1)
                        .shadow(color: Color.black.opacity(0.8), radius: 3, y: 1)
                }
            }
        }
    }

    // MARK: - Formatting & Safe Area Helpers
    private var formattedPlaybackRate: String {
        let rate = coordinator.playbackRate
        if abs(rate.rounded() - rate) < 0.01 { return "\(Int(rate.rounded()))x" }
        if abs((rate * 10).rounded() - (rate * 10)) < 0.01 { return String(format: "%.1fx", rate) }
        return String(format: "%.2fx", rate)
    }

    private var topSafePadding: CGFloat {
        #if os(iOS)
        return max(Self.keyWindowSafeAreaInsets.top + 8, 56)
        #else
        return 18
        #endif
    }

    private var bottomSafeClearance: CGFloat {
        #if os(iOS)
        return max(Self.keyWindowSafeAreaInsets.bottom, 24) + 78
        #else
        return 92
        #endif
    }

    #if os(iOS)
    private static var keyWindowSafeAreaInsets: UIEdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        return window?.safeAreaInsets ?? .zero
    }
    #endif

    private func triggerLightHaptic() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}
