import SwiftUI
import AVFoundation
import QuartzCore

#if os(iOS)
import UIKit

/// Hardware-accelerated, edge-to-edge 9:16 AVPlayerLayer surface for iOS.
/// Eliminates default VideoPlayer letterboxing and synchronously tracks layer bounds
/// with disabled Core Animation actions for zero-lag layout updates.
public struct ReelPlayerRepresentable: UIViewRepresentable {
    public let player: AVPlayer
    public var onFirstFrameRendered: (() -> Void)?

    public init(player: AVPlayer, onFirstFrameRendered: (() -> Void)? = nil) {
        self.player = player
        self.onFirstFrameRendered = onFirstFrameRendered
    }

    public func makeUIView(context: Context) -> ReelPlayerLayerView {
        let view = ReelPlayerLayerView()
        view.backgroundColor = .black
        view.clipsToBounds = true
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.onFirstFrameRendered = onFirstFrameRendered
        view.attach(player: player)
        return view
    }

    public func updateUIView(_ uiView: ReelPlayerLayerView, context: Context) {
        uiView.onFirstFrameRendered = onFirstFrameRendered
        uiView.playerLayer.videoGravity = .resizeAspectFill
        if uiView.playerLayer.player !== player {
            uiView.attach(player: player)
        } else if uiView.playerLayer.isReadyForDisplay {
            uiView.notifyReadyIfNeeded()
        }
    }
}

public final class ReelPlayerLayerView: UIView {
    public override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    public var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    public var onFirstFrameRendered: (() -> Void)?
    private var displayObservation: NSKeyValueObservation?
    private var hasReportedReady: Bool = false

    public func attach(player: AVPlayer) {
        hasReportedReady = false
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.player = player
        startObserving()
    }

    public func startObserving() {
        displayObservation?.invalidate()
        displayObservation = nil

        if playerLayer.isReadyForDisplay {
            notifyReadyIfNeeded()
            return
        }

        displayObservation = playerLayer.observe(
            \.isReadyForDisplay,
            options: [.initial, .new]
        ) { [weak self] observedLayer, _ in
            guard observedLayer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                self?.notifyReadyIfNeeded()
            }
        }
    }

    public func notifyReadyIfNeeded() {
        guard !hasReportedReady, playerLayer.isReadyForDisplay else { return }
        hasReportedReady = true
        displayObservation?.invalidate()
        displayObservation = nil
        onFirstFrameRendered?()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }

    deinit {
        displayObservation?.invalidate()
    }
}
#elseif os(macOS)
import AppKit

/// Cross-platform macOS AVPlayerLayer surface so SPM builds and tests cleanly on macOS.
public struct ReelPlayerRepresentable: NSViewRepresentable {
    public let player: AVPlayer
    public var onFirstFrameRendered: (() -> Void)?

    public init(player: AVPlayer, onFirstFrameRendered: (() -> Void)? = nil) {
        self.player = player
        self.onFirstFrameRendered = onFirstFrameRendered
    }

    public func makeNSView(context: Context) -> ReelPlayerLayerNSView {
        let view = ReelPlayerLayerNSView()
        view.onFirstFrameRendered = onFirstFrameRendered
        view.attach(player: player)
        return view
    }

    public func updateNSView(_ nsView: ReelPlayerLayerNSView, context: Context) {
        nsView.onFirstFrameRendered = onFirstFrameRendered
        if nsView.playerLayer.player !== player {
            nsView.attach(player: player)
        } else if nsView.playerLayer.isReadyForDisplay {
            nsView.notifyReadyIfNeeded()
        }
    }
}

public final class ReelPlayerLayerNSView: NSView {
    public let playerLayer = AVPlayerLayer()
    public var onFirstFrameRendered: (() -> Void)?
    private var displayObservation: NSKeyValueObservation?
    private var hasReportedReady: Bool = false

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        playerLayer.videoGravity = .resizeAspectFill
        layer = playerLayer
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func attach(player: AVPlayer) {
        hasReportedReady = false
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.player = player
        startObserving()
    }

    public func startObserving() {
        displayObservation?.invalidate()
        displayObservation = nil

        if playerLayer.isReadyForDisplay {
            notifyReadyIfNeeded()
            return
        }

        displayObservation = playerLayer.observe(
            \.isReadyForDisplay,
            options: [.initial, .new]
        ) { [weak self] observedLayer, _ in
            guard observedLayer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                self?.notifyReadyIfNeeded()
            }
        }
    }

    public func notifyReadyIfNeeded() {
        guard !hasReportedReady, playerLayer.isReadyForDisplay else { return }
        hasReportedReady = true
        displayObservation?.invalidate()
        displayObservation = nil
        onFirstFrameRendered?()
    }

    public override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }

    deinit {
        displayObservation?.invalidate()
    }
}
#endif
