import SwiftUI
import ReelCore

/// Interactive Sakura Pink cinema timeline scrubber.
/// Displays monospaced elapsed/duration timecodes and expands smoothly while dragging.
public struct ReelScrubberView: View {
    public let currentTime: Double
    public let totalDuration: Double
    public let onSeek: (Double) -> Void
    public let onUserInteraction: () -> Void

    @State private var isScrubbing: Bool = false
    @State private var scrubRatio: Double = 0.0

    public init(
        currentTime: Double,
        totalDuration: Double,
        onSeek: @escaping (Double) -> Void,
        onUserInteraction: @escaping () -> Void
    ) {
        self.currentTime = currentTime
        self.totalDuration = totalDuration
        self.onSeek = onSeek
        self.onUserInteraction = onUserInteraction
    }

    public var body: some View {
        VStack(spacing: 6) {
            timecodeRow
            trackBar
        }
    }

    private var timecodeRow: some View {
        HStack {
            Text(formattedElapsed)
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundColor(isScrubbing ? ReelTheme.sakuraPink : ReelTheme.textPrimary)

            Text("/")
                .font(.caption2)
                .foregroundColor(ReelTheme.textTertiary)

            Text(formattedDuration)
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundColor(ReelTheme.textSecondary)

            Spacer()
        }
        .shadow(color: Color.black.opacity(0.8), radius: 3, y: 1)
    }

    private var trackBar: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let ratio = isScrubbing ? CGFloat(scrubRatio) : normalizedPlayhead
            let fillWidth = max(4, width * ratio)
            let trackHeight: CGFloat = isScrubbing ? 6 : 3
            let knobSize: CGFloat = isScrubbing ? 14 : 8

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.24))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(ReelTheme.sakuraPink)
                    .frame(width: fillWidth, height: trackHeight)
                    .shadow(color: ReelTheme.sakuraPink.opacity(isScrubbing ? 0.65 : 0.25), radius: 4)

                Circle()
                    .fill(Color.white)
                    .frame(width: knobSize, height: knobSize)
                    .shadow(color: ReelTheme.sakuraPink.opacity(0.6), radius: 4)
                    .offset(x: max(0, min(width - knobSize, fillWidth - knobSize / 2)))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .animation(ReelTheme.fastSpring, value: isScrubbing)
            .gesture(scrubGesture(trackWidth: width))
        }
        .frame(height: 22)
    }

    private func scrubGesture(trackWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard hasValidDuration else { return }
                isScrubbing = true
                scrubRatio = clampedRatio(x: value.location.x, width: trackWidth)
                onUserInteraction()
            }
            .onEnded { value in
                guard hasValidDuration else {
                    isScrubbing = false
                    return
                }
                let finalRatio = clampedRatio(x: value.location.x, width: trackWidth)
                onSeek(finalRatio * totalDuration)
                isScrubbing = false
                onUserInteraction()
            }
    }

    private var hasValidDuration: Bool {
        totalDuration.isFinite && !totalDuration.isNaN && totalDuration > 0
    }

    private var normalizedPlayhead: CGFloat {
        guard hasValidDuration, currentTime.isFinite, !currentTime.isNaN else { return 0 }
        return CGFloat(max(0, min(currentTime / totalDuration, 1.0)))
    }

    private func clampedRatio(x: CGFloat, width: CGFloat) -> Double {
        guard width > 0 else { return 0 }
        return max(0, min(Double(x / width), 1.0))
    }

    private var formattedElapsed: String {
        let activeTime = isScrubbing ? (scrubRatio * totalDuration) : currentTime
        return Self.formatTimecode(activeTime)
    }

    private var formattedDuration: String {
        Self.formatTimecode(totalDuration)
    }

    public static func formatTimecode(_ seconds: Double) -> String {
        guard seconds.isFinite, !seconds.isNaN, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
