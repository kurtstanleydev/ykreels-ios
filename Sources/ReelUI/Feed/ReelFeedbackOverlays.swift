import SwiftUI
import ReelCore

/// Non-interactive glassmorphic play/pause feedback badge displayed briefly on tap.
public struct ReelPlayPausePulseView: View {
    public let isPlaying: Bool

    public init(isPlaying: Bool) {
        self.isPlaying = isPlaying
    }

    public var body: some View {
        Image(systemName: isPlaying ? "play.fill" : "pause.fill")
            .font(.system(size: 32, weight: .bold))
            .foregroundColor(ReelTheme.textPrimary)
            .frame(width: 74, height: 74)
            .background(.ultraThinMaterial)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.5), radius: 12)
            .allowsHitTesting(false)
            .transition(.scale.combined(with: .opacity))
    }
}

/// Non-interactive Sakura Pink heart burst badge shown on double-tap.
public struct ReelHeartBurstView: View {
    public let isVisible: Bool

    public init(isVisible: Bool) {
        self.isVisible = isVisible
    }

    public var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 74))
            .foregroundColor(ReelTheme.sakuraPink)
            .shadow(color: ReelTheme.sakuraPink.opacity(0.75), radius: 18)
            .scaleEffect(isVisible ? 1.15 : 0.6)
            .allowsHitTesting(false)
            .transition(.scale.combined(with: .opacity))
    }
}
