import SwiftUI
import ReelCore

/// Library Continue Watching section displaying all active SQLite watch-progress items.
/// Shows real progress bars, episode numbers, and instant exact-timestamp resume.
@MainActor
public struct LibraryContinueWatchingSection: View {
    public let items: [ContinueWatchingItem]
    public let onResume: (ContinueWatchingItem) -> Void
    public let onExplore: () -> Void

    public init(
        items: [ContinueWatchingItem],
        onResume: @escaping (ContinueWatchingItem) -> Void,
        onExplore: @escaping () -> Void
    ) {
        self.items = items
        self.onResume = onResume
        self.onExplore = onExplore
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader

            if items.isEmpty {
                emptyCard
            } else {
                VStack(spacing: 10) {
                    ForEach(items) { item in
                        progressRow(for: item)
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

            if !items.isEmpty {
                Text("\(items.count)")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ReelTheme.sakuraMist)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
            }
        }
        .padding(.horizontal, 16)
    }

    private func progressRow(for item: ContinueWatchingItem) -> some View {
        Button(action: { onResume(item) }) {
            HStack(spacing: 12) {
                thumbnail(for: item.drama)
                progressDetails(for: item)
                Spacer(minLength: 4)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 26))
                    .foregroundColor(ReelTheme.sakuraPink)
            }
            .padding(12)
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

    private func progressDetails(for item: ContinueWatchingItem) -> some View {
        let totalEps = max(item.drama.totalEpisodes, item.progress.lastEpisodeNumber)
        return VStack(alignment: .leading, spacing: 6) {
            Text(item.drama.title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .lineLimit(1)

            HStack(spacing: 6) {
                Text("Ep \(item.progress.lastEpisodeNumber) of \(totalEps)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ReelTheme.sakuraPink)

                Text("• \(item.progress.percentageString)")
                    .font(.caption)
                    .foregroundColor(ReelTheme.textSecondary)
            }

            ProgressView(value: item.progress.progressRatio)
                .tint(ReelTheme.sakuraPink)
        }
    }

    private func thumbnail(for drama: Drama) -> some View {
        DramaCoverImage(drama: drama, cornerRadius: ReelTheme.cornerRadiusSmall)
            .frame(width: 56, height: 78)
            .overlay(
                RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusSmall, style: .continuous)
                    .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
            )
    }

    private var emptyCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "play.rectangle.on.rectangle")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 44, height: 44)
                .background(ReelTheme.sakuraGlow)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            emptyCardCopy
            Spacer()
            discoverButton
        }
        .padding(14)
        .background(.thinMaterial)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
    }

    private var emptyCardCopy: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Nothing in progress")
                .font(.subheadline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            Text("Episodes you start will appear here for instant resume.")
                .font(.caption)
                .foregroundColor(ReelTheme.textSecondary)
        }
    }

    private var discoverButton: some View {
        Button(action: onExplore) {
            Text("Discover")
                .font(.caption.weight(.bold))
                .foregroundColor(.black)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(ReelTheme.sakuraPink)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
