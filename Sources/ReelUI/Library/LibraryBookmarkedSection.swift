import SwiftUI
import ReelCore

/// Library "My List" section showing all SQLite-persisted bookmarked series.
@MainActor
public struct LibraryBookmarkedSection: View {
    public let dramas: [Drama]
    public let onSelectDrama: (Drama) -> Void

    public init(
        dramas: [Drama],
        onSelectDrama: @escaping (Drama) -> Void
    ) {
        self.dramas = dramas
        self.onSelectDrama = onSelectDrama
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader

            if dramas.isEmpty {
                emptyCard
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(dramas) { drama in
                            DramaPosterCard(drama: drama) {
                                onSelectDrama(drama)
                            }
                            .frame(width: 132)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    private var sectionHeader: some View {
        HStack {
            Text("My List")
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)

            Spacer()

            if !dramas.isEmpty {
                Text("\(dramas.count)")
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

    private var emptyCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "bookmark")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 44, height: 44)
                .background(ReelTheme.sakuraGlow)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text("Your list is empty")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)

                Text("Bookmark series from Discover or the player to save them here.")
                    .font(.caption)
                    .foregroundColor(ReelTheme.textSecondary)
            }

            Spacer()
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
}
