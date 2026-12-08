import SwiftUI
import ReelCore
import ReelEngine

#if canImport(UIKit)
import UIKit
#endif

/// Root navigation shell containing the 3-tab experience:
/// Tab 0: Reels (Edge-to-edge vertical short-drama player)
/// Tab 1: Discover (Hero carousel, Continue Watching, genre filter, 2-column poster grid)
/// Tab 2: Library (Continue Watching, My List, Live Feed sync, 250MB LRU cache)
@MainActor
public struct AppRootView: View {
    @ObservedObject private var navigation = AppNavigationCoordinator.shared

    public init() {}

    public var body: some View {
        ZStack(alignment: .bottom) {
            ReelTheme.pureBlack
                .ignoresSafeArea()

            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if navigation.selectedTab != 0 || navigation.isPlayerHUDVisible {
                floatingTabBar
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .tint(ReelTheme.sakuraPink)
        .preferredColorScheme(.dark)
        .task {
            await performLaunchAutoSync()
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch navigation.selectedTab {
        case 0:
            PlayerFeedView()
                .ignoresSafeArea()
        case 1:
            ExploreView()
        case 2:
            LibraryView()
        default:
            PlayerFeedView()
                .ignoresSafeArea()
        }
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            tabBarItem(index: 0, title: "Reels", systemImage: "play.rectangle.on.rectangle.fill")
            tabBarItem(index: 1, title: "Discover", systemImage: "safari.fill")
            tabBarItem(index: 2, title: "Library", systemImage: "books.vertical.fill")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(ReelTheme.glassBorder, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.45), radius: 14, y: 6)
        .padding(.horizontal, 24)
        .padding(.bottom, 10)
    }

    private func tabBarItem(index: Int, title: String, systemImage: String) -> some View {
        let isSelected = navigation.selectedTab == index
        return Button(action: { selectTab(index) }) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: isSelected ? .bold : .medium))

                if isSelected {
                    Text(title)
                        .font(.system(size: 12, weight: .bold))
                }
            }
            .foregroundColor(isSelected ? ReelTheme.sakuraPink : ReelTheme.textTertiary)
            .padding(.horizontal, isSelected ? 15 : 12)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? ReelTheme.sakuraPink.opacity(0.18) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func selectTab(_ index: Int) {
        guard navigation.selectedTab != index else { return }
        #if os(iOS) && canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        withAnimation(ReelTheme.butterSpring) {
            navigation.selectedTab = index
        }
    }

    private func performLaunchAutoSync() async {
        guard await RemoteCatalogSyncService.shared.isAutoSyncEnabled() else { return }
        await CuratedDramaCatalog.shared.syncFromRemote()
    }
}
