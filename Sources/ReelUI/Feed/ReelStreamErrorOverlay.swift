import SwiftUI
import ReelCore

/// Centered Apple glassmorphic stream recovery card presented when AVPlayer encounters
/// a playback failure, allowing immediate retry or skipping to the next episode.
public struct ReelStreamErrorOverlay: View {
    public let errorMessage: String
    public let hasNextEpisode: Bool
    public let onRetry: () -> Void
    public let onNextEpisode: () -> Void

    public init(
        errorMessage: String,
        hasNextEpisode: Bool,
        onRetry: @escaping () -> Void,
        onNextEpisode: @escaping () -> Void
    ) {
        self.errorMessage = errorMessage
        self.hasNextEpisode = hasNextEpisode
        self.onRetry = onRetry
        self.onNextEpisode = onNextEpisode
    }

    public var body: some View {
        VStack(spacing: 16) {
            statusIcon
            errorCopy
            actionButtons
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .frame(maxWidth: 300)
        .background(.thinMaterial)
        .background(Color.black.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusLarge))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusLarge)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.6), radius: 22, y: 10)
        .padding(.horizontal, 28)
    }

    private var statusIcon: some View {
        ZStack {
            Circle()
                .fill(ReelTheme.sakuraGlow)
                .frame(width: 56, height: 56)

            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink)
        }
        .overlay(
            Circle()
                .strokeBorder(ReelTheme.glassBorderHighlight, lineWidth: 0.5)
        )
    }

    private var errorCopy: some View {
        VStack(spacing: 6) {
            Text("Stream Interrupted")
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            Text(errorMessage)
                .font(.caption)
                .foregroundColor(ReelTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button(action: onRetry) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                    Text("Retry Episode")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(ReelTheme.sakuraPink)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            if hasNextEpisode {
                Button(action: onNextEpisode) {
                    HStack(spacing: 8) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Next Episode")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundColor(ReelTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
