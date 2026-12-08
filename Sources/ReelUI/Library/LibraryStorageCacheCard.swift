import SwiftUI
import ReelCore

/// Storage & 250MB LRU disk cache status card with Sakura Pink usage bar
/// and one-tap cache purge trigger.
@MainActor
public struct LibraryStorageCacheCard: View {
    public let cacheUsedMB: Double
    public let cacheLimitMB: Double
    public let onRequestClear: () -> Void

    public init(
        cacheUsedMB: Double,
        cacheLimitMB: Double = 250.0,
        onRequestClear: @escaping () -> Void
    ) {
        self.cacheUsedMB = cacheUsedMB
        self.cacheLimitMB = cacheLimitMB
        self.onRequestClear = onRequestClear
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Storage & Cache")
                .font(.headline.weight(.bold))
                .foregroundColor(ReelTheme.textPrimary)
                .padding(.horizontal, 16)

            cardContent
                .padding(.horizontal, 16)
        }
    }

    private var cardContent: some View {
        let ratio = cacheLimitMB > 0 ? min(max(cacheUsedMB / cacheLimitMB, 0.0), 1.0) : 0.0
        return VStack(alignment: .leading, spacing: 14) {
            storageHeaderRow
            usageBar(ratio: ratio)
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

    private var storageHeaderRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "internaldrive.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(ReelTheme.sakuraPink)
                .frame(width: 38, height: 38)
                .background(ReelTheme.sakuraGlow)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("250MB LRU Video Cache")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(ReelTheme.textPrimary)

                Text(String(format: "%.1f MB of %.0f MB used", cacheUsedMB, cacheLimitMB))
                    .font(.caption)
                    .foregroundColor(ReelTheme.textSecondary)
            }

            Spacer()

            clearCacheButton
        }
    }

    private var clearCacheButton: some View {
        Button(action: onRequestClear) {
            Text("Clear Cache")
                .font(.caption.weight(.bold))
                .foregroundColor(ReelTheme.sakuraPink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }

    private func usageBar(ratio: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.10))

                Capsule()
                    .fill(ReelTheme.sakuraPink)
                    .frame(width: max(proxy.size.width * ratio, ratio > 0 ? 6 : 0))
            }
        }
        .frame(height: 6)
    }
}
