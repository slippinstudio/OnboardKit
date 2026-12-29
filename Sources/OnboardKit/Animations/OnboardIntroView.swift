import AppKit
import QuartzCore
import SwiftUI

/// Renders the configured intro animation before revealing the first onboarding step.
public struct OnboardIntroOverlay: View {
    public let style: OnboardIntroStyle
    public let appIcon: NSImage
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let targetIconFrame: CGRect?
    public let onRevealSurface: (@MainActor () -> Void)?
    public let onComplete: @MainActor () -> Void

    public init(
        style: OnboardIntroStyle,
        appIcon: NSImage,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        targetIconFrame: CGRect? = nil,
        onRevealSurface: (@MainActor () -> Void)? = nil,
        onComplete: @escaping @MainActor () -> Void
    ) {
        self.style = style
        self.appIcon = appIcon
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.targetIconFrame = targetIconFrame
        self.onRevealSurface = onRevealSurface
        self.onComplete = onComplete
    }

    public var body: some View {
        if style == .none {
            Color.clear
                .onAppear {
                    onRevealSurface?()
                    onComplete()
                }
        } else if reduceMotion {
            OnboardReducedMotionIntroView(
                appIcon: appIcon,
                onRevealSurface: onRevealSurface,
                onComplete: onComplete
            )
        } else {
            switch style {
            case .liquidFocus:
                OnboardLiquidFocusIntroView(
                    appIcon: appIcon,
                    reduceMotion: false,
                    animationSpeed: animationSpeed,
                    targetIconFrame: targetIconFrame,
                    onRevealSurface: onRevealSurface,
                    onComplete: onComplete
                )
            case .orbit:
                OnboardOrbitIntroView(
                    appIcon: appIcon,
                    reduceMotion: false,
                    animationSpeed: animationSpeed,
                    targetIconFrame: targetIconFrame,
                    onRevealSurface: onRevealSurface,
                    onComplete: onComplete
                )
            case .shatter:
                OnboardShatterIntroView(
                    appIcon: appIcon,
                    reduceMotion: false,
                    animationSpeed: animationSpeed,
                    onRevealSurface: onRevealSurface,
                    onComplete: onComplete
                )
            case .none:
                EmptyView()
            }
        }
    }
}

private struct OnboardReducedMotionIntroView: View {
    let appIcon: NSImage
    let onRevealSurface: (@MainActor () -> Void)?
    let onComplete: @MainActor () -> Void

    @State private var opacity: Double = 0

    var body: some View {
        Image(nsImage: appIcon)
            .resizable()
            .scaledToFit()
            .frame(width: 120, height: 120)
            .opacity(opacity)
            .task {
                onRevealSurface?()
                withAnimation(.easeOut(duration: 0.15)) {
                    opacity = 1
                }
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled else { return }
                onComplete()
            }
    }
}

enum OnboardIntroHostHelpers {
    static func extractIconCGImage(from image: NSImage) -> CGImage? {
        // Request enough pixels for Retina rendering and brief scale overshoot.
        var rect = CGRect(x: 0, y: 0, width: 512, height: 512)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    static func applyGlideToHero(
        layer: CALayer,
        iconSize: CGFloat,
        bounds: CGRect,
        targetIconFrame: CGRect?,
        duration: Double
    ) {
        if let target = targetIconFrame {
            let heroCenter = CGPoint(x: target.midX, y: bounds.height - target.midY)
            let targetScale = target.width / iconSize

            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = layer.position
            move.toValue = heroCenter
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = targetScale

            let group = CAAnimationGroup()
            group.animations = [move, scale]
            group.duration = duration
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.position = heroCenter
            layer.transform = CATransform3DMakeScale(targetScale, targetScale, 1)
            layer.opacity = 1
            CATransaction.commit()
            layer.add(group, forKey: "glideHero")
        } else {
            let heroCenter = CGPoint(x: bounds.width / 2, y: bounds.height - 98)
            let targetScale = 80.0 / iconSize
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = layer.position
            move.toValue = heroCenter
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = targetScale
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1.0
            fade.toValue = 0.0

            let group = CAAnimationGroup()
            group.animations = [move, scale, fade]
            group.duration = duration
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.position = heroCenter
            layer.transform = CATransform3DMakeScale(targetScale, targetScale, 1)
            layer.opacity = 0
            CATransaction.commit()
            layer.add(group, forKey: "glideHero")
        }
    }
}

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

// MARK: - Depth Pull Focus (LiquidFocus)

/// Smooth depth-of-field pull-focus intro: the icon emerges from soft optical bokeh
/// into razor-sharp focus, sweeps with a diagonal glass highlight, then glides to the hero icon slot.
public struct OnboardLiquidFocusIntroView: View {
    public let appIcon: NSImage
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let targetIconFrame: CGRect?
    public let onRevealSurface: (@MainActor () -> Void)?
    public let onComplete: @MainActor () -> Void

    private let baseIconSize: CGFloat = 124
    @State private var scale: CGFloat = 1.55
    @State private var blurRadius: CGFloat = 26
    @State private var opacity: Double = 0
    @State private var glowScale: CGFloat = 1.7
    @State private var glowOpacity: Double = 0
    @State private var sheenOffset: CGFloat = -160
    @State private var sheenOpacity: Double = 0
    @State private var offsetX: CGFloat = 0
    @State private var offsetY: CGFloat = 0
    @State private var latestTargetIconFrame: CGRect?
    @State private var latestCanvasSize: CGSize = .zero

    public init(
        appIcon: NSImage,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        targetIconFrame: CGRect? = nil,
        onRevealSurface: (@MainActor () -> Void)? = nil,
        onComplete: @escaping @MainActor () -> Void
    ) {
        self.appIcon = appIcon
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.targetIconFrame = targetIconFrame
        self.onRevealSurface = onRevealSurface
        self.onComplete = onComplete
        self._latestTargetIconFrame = State(initialValue: targetIconFrame)
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.accentColor.opacity(0.32), Color.purple.opacity(0.14), Color.clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 130
                        )
                    )
                    .frame(width: 260, height: 260)
                    .scaleEffect(glowScale)
                    .opacity(glowOpacity)

                Image(nsImage: appIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: baseIconSize, height: baseIconSize)
                    .overlay(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.52), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 80, height: 200)
                        .rotationEffect(.degrees(24))
                        .offset(x: sheenOffset)
                        .opacity(sheenOpacity)
                        .mask(
                            Image(nsImage: appIcon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: baseIconSize, height: baseIconSize)
                        )
                    )
                    .scaleEffect(scale)
                    .blur(radius: blurRadius)
                    .opacity(opacity)
                    .offset(x: offsetX, y: offsetY)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                latestTargetIconFrame = targetIconFrame
                latestCanvasSize = geo.size
            }
            .onChange(of: targetIconFrame) { newFrame in
                latestTargetIconFrame = newFrame
            }
            .onChange(of: geo.size) { newSize in
                latestCanvasSize = newSize
            }
            .task {
                let speed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
                if reduceMotion {
                    onRevealSurface?()
                    withAnimation(.easeOut(duration: 0.15)) {
                        scale = 1
                        blurRadius = 0
                        opacity = 1
                    }
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    onComplete()
                    return
                }

                withAnimation(.spring(response: 0.54 / speed, dampingFraction: 0.78)) {
                    scale = 1.0
                    blurRadius = 0
                    opacity = 1
                }
                withAnimation(.easeOut(duration: 0.56 / speed)) {
                    glowScale = 1.08
                    glowOpacity = 1
                }

                try? await Task.sleep(for: .milliseconds(Int((320.0 / speed).rounded())))
                guard !Task.isCancelled else { return }

                sheenOpacity = 1
                withAnimation(.easeInOut(duration: 0.34 / speed)) {
                    sheenOffset = 160
                }

                try? await Task.sleep(for: .milliseconds(Int((340.0 / speed).rounded())))
                guard !Task.isCancelled else { return }

                onRevealSurface?()
                let canvasSize = latestCanvasSize == .zero ? geo.size : latestCanvasSize
                if let target = latestTargetIconFrame {
                    let dx = target.midX - canvasSize.width / 2
                    let dy = target.midY - canvasSize.height / 2
                    let targetScale = target.width / baseIconSize
                    withAnimation(.easeInOut(duration: 0.32 / speed)) {
                        glowOpacity = 0
                        sheenOpacity = 0
                        offsetX = dx
                        offsetY = dy
                        scale = targetScale
                    }
                } else {
                    withAnimation(.easeInOut(duration: 0.32 / speed)) {
                        opacity = 0
                        glowOpacity = 0
                        sheenOpacity = 0
                        offsetY = -42
                        scale = 0.72
                    }
                }

                try? await Task.sleep(for: .milliseconds(Int((340.0 / speed).rounded())))
                guard !Task.isCancelled else { return }
                onComplete()
            }
        }
    }
}

// MARK: - Orbital Convergence (Orbit)

/// Orbital convergence intro: luminous particles spiral inward along 3 tilted rings,
/// collapse in a flash ring, and spring the full app icon into place before gliding up.
public struct OnboardOrbitIntroView: View {
    public let appIcon: NSImage
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let targetIconFrame: CGRect?
    public let onRevealSurface: (@MainActor () -> Void)?
    public let onComplete: @MainActor () -> Void

    public init(
        appIcon: NSImage,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        targetIconFrame: CGRect? = nil,
        onRevealSurface: (@MainActor () -> Void)? = nil,
        onComplete: @escaping @MainActor () -> Void
    ) {
        self.appIcon = appIcon
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.targetIconFrame = targetIconFrame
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
            OnboardOrbitRepresentable(
                appIcon: appIcon,
                reduceMotion: false,
                animationSpeed: animationSpeed,
                targetIconFrame: targetIconFrame,
                onRevealSurface: onRevealSurface,
                onComplete: onComplete
            )
        }
    }
}

private struct OnboardOrbitRepresentable: NSViewRepresentable {
    let appIcon: NSImage
    let reduceMotion: Bool
    let animationSpeed: Double
    let targetIconFrame: CGRect?
    let onRevealSurface: (@MainActor () -> Void)?
    let onComplete: @MainActor () -> Void

    func makeNSView(context: Context) -> OnboardOrbitHostView {
        let view = OnboardOrbitHostView(
            image: appIcon,
            reduceMotion: reduceMotion,
            animationSpeed: animationSpeed
        )
        view.targetIconFrame = targetIconFrame
        view.play(onRevealSurface: onRevealSurface, completion: onComplete)
        return view
    }

    func updateNSView(_ nsView: OnboardOrbitHostView, context: Context) {
        nsView.targetIconFrame = targetIconFrame
    }

    static func dismantleNSView(_ nsView: OnboardOrbitHostView, coordinator: ()) {
        nsView.cancel()
    }
}

@MainActor
final class OnboardOrbitHostView: NSView {
    private var task: Task<Void, Never>?
    private var didStartAnimation = false
    private var didDeliverCompletion = false
    private var pendingReveal: (@MainActor () -> Void)?
    private var pendingCompletion: (@MainActor () -> Void)?
    private let particlesLayer = CALayer()
    private let flashLayer = CAShapeLayer()
    private let iconLayer = CALayer()
    private let appIcon: NSImage
    private let reduceMotion: Bool
    private let animationSpeed: Double
    var targetIconFrame: CGRect?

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
        if particlesLayer.superlayer == nil {
            setupLayers()
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            particlesLayer.frame = bounds
            if !didStartAnimation {
                let center = iconCenter
                let size = iconSize
                let ringRect = CGRect(x: center.x - 52, y: center.y - 52, width: 104, height: 104)
                flashLayer.frame = ringRect
                iconLayer.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
            }
            CATransaction.commit()
        }
        startTimelineIfReady()
    }

    private var iconCenter: CGPoint {
        CGPoint(x: bounds.width / 2, y: bounds.height * 0.56)
    }

    private var iconSize: CGFloat { 120 }

    private func setupLayers() {
        particlesLayer.frame = bounds
        layer?.addSublayer(particlesLayer)

        let center = iconCenter
        let size = iconSize

        let ringRect = CGRect(x: center.x - 52, y: center.y - 52, width: 104, height: 104)
        flashLayer.frame = ringRect
        flashLayer.path = CGPath(ellipseIn: CGRect(origin: .zero, size: ringRect.size), transform: nil)
        flashLayer.fillColor = nil
        effectiveAppearance.performAsCurrentDrawingAppearance {
            flashLayer.strokeColor = NSColor.controlAccentColor.withAlphaComponent(0.75).cgColor
        }
        flashLayer.lineWidth = 3.0
        flashLayer.opacity = 0
        layer?.addSublayer(flashLayer)

        iconLayer.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        iconLayer.contentsScale = 2
        iconLayer.contents = OnboardIntroHostHelpers.extractIconCGImage(from: appIcon)
        iconLayer.contentsGravity = .resizeAspect
        iconLayer.opacity = 0
        layer?.addSublayer(iconLayer)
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
        if particlesLayer.superlayer == nil {
            setupLayers()
        }
        didStartAnimation = true

        let speed = animationSpeed
        launchOrbitalParticles(speed: speed)

        task = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(Int((760.0 / speed).rounded())))
                guard let self, !Task.isCancelled else { return }
                self.igniteIcon(speed: speed)
                try await Task.sleep(for: .milliseconds(Int((540.0 / speed).rounded())))
                guard !Task.isCancelled else { return }
                self.pendingReveal?()
                self.glideToHero(speed: speed)
                try await Task.sleep(for: .milliseconds(Int((360.0 / speed).rounded())))
                guard !Task.isCancelled else { return }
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
        for dot in particlesLayer.sublayers ?? [] {
            dot.removeAllAnimations()
            dot.removeFromSuperlayer()
        }
        flashLayer.removeAllAnimations()
        iconLayer.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        flashLayer.opacity = 0
        iconLayer.opacity = 0
        iconLayer.transform = CATransform3DIdentity
        CATransaction.commit()
    }

    private func launchOrbitalParticles(speed: Double) {
        let center = iconCenter
        let colors: [NSColor] = [.systemBlue, .systemIndigo, .systemPurple, .systemCyan, .systemTeal]
        let particleCount = 18
        let samples = 24
        let duration = 0.78 / speed

        for index in 0..<particleCount {
            let dotSize = CGFloat(6 + (index % 4) * 2)
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: dotSize, height: dotSize)
            dot.cornerRadius = dotSize / 2
            effectiveAppearance.performAsCurrentDrawingAppearance {
                let resolvedColor = colors[index % colors.count].cgColor
                dot.backgroundColor = resolvedColor
                dot.shadowColor = resolvedColor
            }
            dot.shadowOpacity = 0.8
            dot.shadowRadius = 6
            dot.shadowOffset = .zero
            dot.opacity = 0
            particlesLayer.addSublayer(dot)

            let orbitTilt = Double(index % 3) * (Double.pi / 3.0)
            let startAngle = Double(index) * (Double.pi * 2.0 / Double(particleCount))
            let startRadius = 152.0 + Double(index % 3) * 18.0

            var points: [CGPoint] = []
            for s in 0...samples {
                let t = Double(s) / Double(samples)
                let eased = 1.0 - pow(1.0 - t, 2.2)
                let radius = startRadius * (1.0 - eased)
                let angle = startAngle + eased * Double.pi * 1.65
                let ex = cos(angle) * radius
                let ey = sin(angle) * radius * 0.52
                let rx = ex * cos(orbitTilt) - ey * sin(orbitTilt)
                let ry = ex * sin(orbitTilt) + ey * cos(orbitTilt)
                points.append(CGPoint(x: center.x + rx, y: center.y + ry))
            }

            let pathAnim = CAKeyframeAnimation(keyPath: "position")
            pathAnim.values = points
            pathAnim.duration = duration
            pathAnim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            let fadeAnim = CAKeyframeAnimation(keyPath: "opacity")
            fadeAnim.values = [0.0, 1.0, 1.0, 0.0]
            fadeAnim.keyTimes = [0, 0.16, 0.82, 1]
            fadeAnim.duration = duration

            let scaleAnim = CAKeyframeAnimation(keyPath: "transform.scale")
            scaleAnim.values = [0.5, 1.2, 0.85, 0.3]
            scaleAnim.keyTimes = [0, 0.25, 0.78, 1]
            scaleAnim.duration = duration

            let group = CAAnimationGroup()
            group.animations = [pathAnim, fadeAnim, scaleAnim]
            group.duration = duration
            dot.add(group, forKey: "orbit")
        }
    }

    private func igniteIcon(speed: Double) {
        let ringScale = CABasicAnimation(keyPath: "transform.scale")
        ringScale.fromValue = 0.2
        ringScale.toValue = 1.85
        let ringFade = CABasicAnimation(keyPath: "opacity")
        ringFade.fromValue = 0.78
        ringFade.toValue = 0.0
        let ringGroup = CAAnimationGroup()
        ringGroup.animations = [ringScale, ringFade]
        ringGroup.duration = 0.52 / speed
        ringGroup.timingFunction = CAMediaTimingFunction(name: .easeOut)
        flashLayer.add(ringGroup, forKey: "flash")

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        iconLayer.opacity = 1
        CATransaction.commit()

        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = 0.18
        pop.toValue = 1.0
        pop.stiffness = CGFloat(210.0 * speed * speed)
        pop.damping = CGFloat(14.0 * speed)
        pop.duration = 0.52 / speed
        iconLayer.add(pop, forKey: "ignitePop")
    }

    private func glideToHero(speed: Double) {
        OnboardIntroHostHelpers.applyGlideToHero(
            layer: iconLayer,
            iconSize: iconSize,
            bounds: bounds,
            targetIconFrame: targetIconFrame,
            duration: 0.34 / speed
        )
    }

    func cancel() {
        pendingReveal = nil
        pendingCompletion = nil
        task?.cancel()
        task = nil
        for dot in particlesLayer.sublayers ?? [] {
            dot.removeAllAnimations()
        }
        flashLayer.removeAllAnimations()
        iconLayer.removeAllAnimations()
    }
}
