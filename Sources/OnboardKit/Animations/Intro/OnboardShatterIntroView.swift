import AppKit
import QuartzCore
import SwiftUI

/// Signature opening animation: icon pops in, shakes to build tension,
/// and shatters into a 4×4 grid of spinning shards before fading into the welcome card.
public struct OnboardShatterIntroView: View {
    public let appIcon: NSImage
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let onRevealSurface: (@MainActor () -> Void)?
    public let onComplete: @MainActor () -> Void

    public init(
        appIcon: NSImage,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        onRevealSurface: (@MainActor () -> Void)? = nil,
        onComplete: @escaping @MainActor () -> Void
    ) {
        self.appIcon = appIcon
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.onRevealSurface = onRevealSurface
        self.onComplete = onComplete
    }

    public var body: some View {
        if reduceMotion {
            OnboardReducedMotionIntroView(
                appIcon: appIcon,
                onRevealSurface: onRevealSurface,
                onComplete: onComplete
            )
        } else {
            OnboardShatterRepresentable(
                appIcon: appIcon,
                reduceMotion: false,
                animationSpeed: animationSpeed,
                onRevealSurface: onRevealSurface,
                onComplete: onComplete
            )
        }
    }
}

private struct OnboardShatterRepresentable: NSViewRepresentable {
    let appIcon: NSImage
    let reduceMotion: Bool
    let animationSpeed: Double
    let onRevealSurface: (@MainActor () -> Void)?
    let onComplete: @MainActor () -> Void

    func makeNSView(context: Context) -> OnboardShatterHostView {
        let view = OnboardShatterHostView(
            image: appIcon,
            reduceMotion: reduceMotion,
            animationSpeed: animationSpeed
        )
        view.play(onRevealSurface: onRevealSurface, completion: onComplete)
        return view
    }

    func updateNSView(_ nsView: OnboardShatterHostView, context: Context) {}

    static func dismantleNSView(_ nsView: OnboardShatterHostView, coordinator: ()) {
        nsView.cancel()
    }
}

@MainActor
final class OnboardShatterHostView: NSView {
    private var task: Task<Void, Never>?
    private var didStartAnimation = false
    private var didDeliverCompletion = false
    private var pendingReveal: (@MainActor () -> Void)?
    private var pendingCompletion: (@MainActor () -> Void)?
    private let icon = CALayer()
    private let particles = CALayer()
    private let appIcon: NSImage
    private let reduceMotion: Bool
    private let animationSpeed: Double

    public init(image: NSImage, reduceMotion: Bool, animationSpeed: Double = 1.0) {
        self.appIcon = image
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        task?.cancel()
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else {
            pauseForDetach()
            return
        }
        startTimelineIfReady()
    }

    public override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0 else { return }
        if icon.superlayer == nil {
            setupLayers()
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            particles.frame = bounds
            if !didStartAnimation {
                let size: CGFloat = 136
                let origin = CGPoint(x: (bounds.width - size) / 2, y: bounds.height * 0.61 - size / 2)
                icon.frame = CGRect(origin: origin, size: CGSize(width: size, height: size))
            }
            CATransaction.commit()
        }
        startTimelineIfReady()
    }

    private func setupLayers() {
        let size: CGFloat = 136
        let origin = CGPoint(x: (bounds.width - size) / 2, y: bounds.height * 0.61 - size / 2)
        icon.frame = CGRect(origin: origin, size: CGSize(width: size, height: size))
        icon.contentsScale = 2
        icon.contents = OnboardIntroHostHelpers.extractIconCGImage(from: appIcon)
        icon.contentsGravity = .resizeAspect
        particles.frame = bounds
        layer?.addSublayer(icon)
        layer?.addSublayer(particles)
    }

    func play(onRevealSurface: (@MainActor () -> Void)?, completion: @escaping @MainActor () -> Void) {
        guard !didStartAnimation, !didDeliverCompletion, pendingCompletion == nil else { return }
        pendingReveal = onRevealSurface
        pendingCompletion = completion
        startTimelineIfReady()
    }

    private func startTimelineIfReady() {
        guard !didStartAnimation, !didDeliverCompletion, pendingCompletion != nil, window != nil else { return }

        if reduceMotion {
            didStartAnimation = true
            let revealSurface = pendingReveal
            revealSurface?()
            task = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(150))
                guard let self, !Task.isCancelled else { return }
                self.deliverCompletion()
            }
            return
        }

        guard bounds.width > 0, bounds.height > 0 else { return }
        if icon.superlayer == nil {
            setupLayers()
        }
        didStartAnimation = true
        let entranceMs = Int((1180.0 / animationSpeed).rounded())
        let burstMs = Int((500.0 / animationSpeed).rounded())
        startEntranceAnimation()
        task = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(entranceMs))
                guard let self, !Task.isCancelled else { return }
                self.burst()
                try await Task.sleep(for: .milliseconds(burstMs))
                guard !Task.isCancelled else { return }
                self.pendingReveal?()
                self.deliverCompletion()
            } catch is CancellationError {
                // Closing or leaving the view cancels the opening timeline.
            } catch {}
        }
    }

    private func deliverCompletion() {
        guard !didDeliverCompletion else { return }
        didDeliverCompletion = true
        let completion = pendingCompletion
        pendingReveal = nil
        pendingCompletion = nil
        completion?()
    }

    private func pauseForDetach() {
        task?.cancel()
        task = nil
        didStartAnimation = false
        icon.removeAllAnimations()
        icon.isHidden = false
        for shard in particles.sublayers ?? [] {
            shard.removeAllAnimations()
            shard.removeFromSuperlayer()
        }
    }

    private func startEntranceAnimation() {
        let scale = CAKeyframeAnimation(keyPath: "transform.scale")
        scale.values = [0.12, 1.09, 1, 1.06, 0.96, 1.12]
        scale.keyTimes = [0, 0.44, 0.58, 0.87, 0.94, 1]
        let shake = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        shake.values = [0, 0, -0.087, 0.087, -0.122, 0.122, -0.052, 0]
        shake.keyTimes = [0, 0.58, 0.66, 0.73, 0.80, 0.87, 0.94, 1]
        let group = CAAnimationGroup()
        group.animations = [scale, shake]
        group.duration = 1.18 / animationSpeed
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        icon.add(group, forKey: "entrance")
    }

    func cancel() {
        pendingReveal = nil
        pendingCompletion = nil
        task?.cancel()
        task = nil
        icon.removeAllAnimations()
        for shard in particles.sublayers ?? [] {
            shard.removeAllAnimations()
        }
    }

    private func burst() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        icon.isHidden = true
        for y in 0..<4 {
            for x in 0..<4 {
                let shard = CALayer()
                shard.contents = icon.contents
                shard.contentsRect = CGRect(x: CGFloat(x) / 4, y: CGFloat(y) / 4, width: 0.25, height: 0.25)
                shard.frame = CGRect(
                    x: icon.frame.minX + CGFloat(x) * 34,
                    y: icon.frame.maxY - CGFloat(y + 1) * 34,
                    width: 34,
                    height: 34
                )
                particles.addSublayer(shard)
                let move = CABasicAnimation(keyPath: "position")
                move.fromValue = shard.position
                move.toValue = CGPoint(
                    x: shard.position.x + (CGFloat(x) - 1.5) * 98,
                    y: shard.position.y - (CGFloat(y) - 1.5) * 92
                )
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 1
                fade.toValue = 0
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = 0
                spin.toValue = Double(x - y) * 0.28
                let group = CAAnimationGroup()
                group.animations = [move, fade, spin]
                group.duration = 0.5 / animationSpeed
                group.timingFunction = CAMediaTimingFunction(name: .easeOut)
                shard.opacity = 0
                shard.add(group, forKey: "scatter")
            }
        }
        CATransaction.commit()
    }
}
