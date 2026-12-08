import SwiftUI
import ReelCore

/// Coupled view item combining a drama with its active SQLite playback progress.
public struct ContinueWatchingItem: Identifiable, Hashable, Sendable {
    public var id: String { drama.id }
    public let drama: Drama
    public let progress: PlaybackProgress

    public init(drama: Drama, progress: PlaybackProgress) {
        self.drama = drama
        self.progress = progress
    }
}

/// Horizontal Continue Watching rail shown on Discover when active progress exists.
/// Displays keyframe thumbnail, drama title, Ep N badge, Sakura Pink progress bar,
/// and instant resume at exact timestamp.
@MainActor
public struct ContinueWatchingRail: View {
    public let items: [ContinueWatchingItem]
    public let onResume: (ContinueWatchingItem) -> Void

    public init(
        items: [ContinueWatchingItem],
        onResume: @escaping (ContinueWatchingItem) -> Void
    ) {
        self.items = items
        self.onResume = onResume
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        resumeCard(for: item)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var sectionHeader: some View {
        HStack {
            Text("Continue Watching")
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            Spacer()

            Text("\(items.count)")
                .font(.caption.weight(.bold))
                .foregroundColor(ReelTheme.sakuraMist)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
        }
        .padding(.horizontal, 16)
    }

    private func resumeCard(for item: ContinueWatchingItem) -> some View {
        Button(action: { onResume(item) }) {
            HStack(spacing: 12) {
                thumbnailView(for: item.drama)
                metadataColumn(for: item)
            }
            .padding(10)
            .frame(width: 248, alignment: .leading)
            .background(.thinMaterial)
            .background(Color.white.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                    .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func thumbnailView(for drama: Drama) -> some View {
        ZStack {
            DramaCoverImage(drama: drama, cornerRadius: ReelTheme.cornerRadiusSmall)
                .frame(width: 58, height: 82)

            Color.black.opacity(0.28)
                .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusSmall, style: .continuous))

            Image(systemName: "play.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 30, height: 30)
                .background(.ultraThinMaterial)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
        }
        .frame(width: 58, height: 82)
    }

    private func metadataColumn(for item: ContinueWatchingItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.drama.title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(2)

            HStack(spacing: 6) {
                Text("Ep \(item.progress.lastEpisodeNumber)")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ReelTheme.sakuraPink)

                Text(item.progress.percentageString)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(ReelTheme.textSecondary)
            }

            ProgressView(value: item.progress.progressRatio)
                .tint(ReelTheme.sakuraPink)
        }
    }
}
