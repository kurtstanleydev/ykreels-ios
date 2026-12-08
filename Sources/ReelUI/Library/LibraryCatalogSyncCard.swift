import SwiftUI
import ReelCore

/// Live AI Drama Auto-Update Card for the Library tab.
/// Displays live SQLite series and episode counts, last synced timestamp,
/// auto-update on launch toggle, and one-tap manual sync.
@MainActor
public struct LibraryCatalogSyncCard: View {
    public let dramaCount: Int
    public let episodeCount: Int
    public let lastSyncedAt: Date?
    @Binding public var autoSyncEnabled: Bool
    public let isSyncing: Bool
    public let syncStatus: String
    public let onSyncNow: () -> Void

    public init(
        dramaCount: Int,
        episodeCount: Int,
        lastSyncedAt: Date?,
        autoSyncEnabled: Binding<Bool>,
        isSyncing: Bool,
        syncStatus: String,
        onSyncNow: @escaping () -> Void
    ) {
        self.dramaCount = dramaCount
        self.episodeCount = episodeCount
        self.lastSyncedAt = lastSyncedAt
        self._autoSyncEnabled = autoSyncEnabled
        self.isSyncing = isSyncing
        self.syncStatus = syncStatus
        self.onSyncNow = onSyncNow
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Live Drama Feed")
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .padding(.horizontal, 16)

            cardContent
                .padding(.horizontal, 16)
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            statsHeader

            Divider()
                .background(ReelTheme.glassBorder)

            autoSyncToggleRow

            syncActionRow
        }
        .padding(14)
        .background(.thinMaterial)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ReelTheme.cornerRadiusMedium, style: .continuous)
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
    }

    private var statsHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 38, height: 38)
                .background(ReelTheme.sakuraGlow)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("\(dramaCount) Series • \(episodeCount) Episodes")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)

                Text(lastSyncedSummary)
                    .font(.caption)
                    .foregroundColor(ReelTheme.textSecondary)
            }

            Spacer()
        }
    }

    private var autoSyncToggleRow: some View {
        Toggle(isOn: $autoSyncEnabled) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Auto-Update on Launch")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(ReelTheme.textPrimary)

                Text("Fetch newly added series automatically")
                    .font(.caption2)
                    .foregroundColor(ReelTheme.textSecondary)
            }
        }
        .tint(ReelTheme.sakuraPink)
    }

    private var syncActionRow: some View {
        HStack(spacing: 10) {
            Text(syncStatus)
                .font(.caption)
                .foregroundColor(ReelTheme.sakuraMist)
                .lineLimit(1)

            Spacer()

            Button(action: onSyncNow) {
                HStack(spacing: 6) {
                    if isSyncing {
                        ProgressView()
                            .tint(.black)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                    }
                    Text(isSyncing ? "Syncing..." : "Sync New Dramas")
                        .font(.caption.weight(.bold))
                }
                .foregroundColor(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(ReelTheme.sakuraPink)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isSyncing)
        }
    }

    private var lastSyncedSummary: String {
        guard let lastSyncedAt else {
            return "Last synced: Not yet synced"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return "Last synced \(formatter.localizedString(for: lastSyncedAt, relativeTo: Date()))"
    }
}
