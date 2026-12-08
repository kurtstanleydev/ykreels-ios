import SwiftUI
import ReelCore
import ReelPlayer

/// Shared singleton navigation coordinator for cross-tab switching and playback handoff.
@MainActor
public final class AppNavigationCoordinator: ObservableObject {
    public static let shared = AppNavigationCoordinator()

    @Published public var selectedTab: Int = 0
    @Published public var isPlayerHUDVisible: Bool = true

    public init() {}

    public func switchToFeed() {
        selectedTab = 0
    }

    public func switchToDiscover() {
        selectedTab = 1
    }

    public func switchToLibrary() {
        selectedTab = 2
    }

    public func playDrama(
        _ drama: Drama,
        episodes: [Episode],
        startingAt index: Int = 0,
        initialSeek: Double = 0.0
    ) {
        guard !episodes.isEmpty else { return }
        PlayerPoolCoordinator.shared.loadEpisodes(
            episodes,
            dramaTitle: drama.title,
            coverURL: drama.coverURL,
            startingAt: index,
            initialSeek: initialSeek
        )
        isPlayerHUDVisible = true
        selectedTab = 0
    }
}
