import SwiftUI
import ReelCore

#if canImport(UIKit)
import UIKit
#endif

/// High-performance drama poster artwork loader.
/// Prioritizes instant 0ms pre-bundled asset catalog lookup on iOS, falls back to
/// remote AsyncImage loading, and renders a dark obsidian + Sakura Pink atmospheric
/// placeholder while loading or on failure (never a blank black box).
public struct DramaCoverImage: View {
    public let drama: Drama
    public var cornerRadius: CGFloat = ReelTheme.cornerRadiusMedium

    public init(drama: Drama, cornerRadius: CGFloat = ReelTheme.cornerRadiusMedium) {
        self.drama = drama
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        GeometryReader { proxy in
            coverContent
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var coverContent: some View {
        #if os(iOS) && canImport(UIKit)
        if let bundledImage = UIImage(named: drama.id, in: .main, with: nil) {
            Image(uiImage: bundledImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            remoteAsyncImage
        }
        #else
        remoteAsyncImage
        #endif
    }

    private var remoteAsyncImage: some View {
        AsyncImage(
            url: drama.coverURL,
            transaction: Transaction(animation: .easeInOut(duration: 0.22))
        ) { phase in
            if let image = phase.image {
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                atmosphericPlaceholder
            }
        }
    }

    private var atmosphericPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.08, blue: 0.11),
                    Color(red: 0.04, green: 0.04, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [ReelTheme.sakuraPink.opacity(0.18), Color.clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 160
            )

            VStack(spacing: 8) {
                Image(systemName: "film.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(ReelTheme.sakuraPink.opacity(0.85))

                Text(drama.title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ReelTheme.textPrimary.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 10)
            }
        }
    }
}
