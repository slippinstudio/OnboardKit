import AppKit
import QuartzCore
import SwiftUI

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
