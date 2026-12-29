import AppKit
import QuartzCore
import SwiftUI

/// Renders the completion checkmark with the configured celebration animation.
public struct OnboardCelebrationView: View {
    public let style: OnboardCelebrationStyle
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let size: CGFloat

    public init(
        style: OnboardCelebrationStyle,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        size: CGFloat = 64
    ) {
        self.style = style
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.size = size
    }

    public var body: some View {
        Group {
            if reduceMotion || style == .none {
                staticCheckmark
            } else {
                switch style {
                case .confetti:
                    Color.clear
                        .frame(width: size, height: size)
                        .overlay(
                            OnboardConfettiCelebrationView(animationSpeed: animationSpeed, size: size)
                                .frame(width: size * 2.4, height: size * 2.4)
                                .allowsHitTesting(false)
                        )
                case .pulse:
                    OnboardPulseCelebrationView(animationSpeed: animationSpeed, size: size)
                case .none:
                    staticCheckmark
                }
            }
        }
        .frame(width: size, height: size)
    }

    private var staticCheckmark: some View {
        Image(systemName: "checkmark.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color(nsColor: .systemGreen))
            .frame(width: size, height: size)
    }
}

/// Signature completion animation: green checkmark pops with a spring
/// while 24 confetti particles burst radially and spin outward.
public struct OnboardConfettiCelebrationView: View {
    public let animationSpeed: Double
    public let size: CGFloat

    public init(animationSpeed: Double = 1.0, size: CGFloat = 64) {
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.size = size
    }

    public var body: some View {
        OnboardConfettiRepresentable(animationSpeed: animationSpeed, size: size)
    }
}

private struct OnboardConfettiRepresentable: NSViewRepresentable {
    let animationSpeed: Double
    let size: CGFloat

    func makeNSView(context: Context) -> OnboardConfettiHostView {
        OnboardConfettiHostView(animationSpeed: animationSpeed, iconSize: size)
    }

    func updateNSView(_ nsView: OnboardConfettiHostView, context: Context) {}
}

@MainActor
final class OnboardConfettiHostView: NSView {
    private let iconLayer = CALayer()
    private let animationSpeed: Double
    private let iconSize: CGFloat
    private var didCelebrate = false
    private(set) var lastBurstCenter: CGPoint?

    init(frame frameRect: NSRect = .zero, animationSpeed: Double = 1.0, iconSize: CGFloat = 64) {
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.iconSize = iconSize
        super.init(frame: frameRect)
        wantsLayer = true
        clipsToBounds = false
        iconLayer.contentsScale = 2
        iconLayer.contentsGravity = .resizeAspect
        layer?.addSublayer(iconLayer)
        updateCheckmarkImage()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let origin = CGPoint(x: (bounds.width - iconSize) / 2, y: (bounds.height - iconSize) / 2)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        iconLayer.frame = CGRect(origin: origin, size: CGSize(width: iconSize, height: iconSize))
        CATransaction.commit()
        startCelebrationIfReady()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateCheckmarkImage()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateCheckmarkImage()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        updateCheckmarkImage()
        startCelebrationIfReady()
    }

    private func startCelebrationIfReady() {
        guard !didCelebrate, window != nil, bounds.width > 0, bounds.height > 0 else { return }
        didCelebrate = true
        celebrate()
    }

    private func updateCheckmarkImage() {
        let scale = window?.backingScaleFactor ?? 2
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: iconSize, weight: .regular)
        guard let symbol = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(symbolConfig)
        else { return }
        iconLayer.contentsScale = scale
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let targetSize = CGSize(width: iconSize, height: iconSize)
            let tinted = NSImage(size: targetSize, flipped: false) { rect in
                symbol.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                NSColor.systemGreen.setFill()
                rect.fill(using: .sourceAtop)
                return true
            }
            var rect = CGRect(origin: .zero, size: targetSize)
            let hints: [NSImageRep.HintKey: Any] = [
                .ctm: NSAffineTransform(transform: AffineTransform(scale: scale))
            ]
            iconLayer.contents = tinted.cgImage(forProposedRect: &rect, context: nil, hints: hints)
        }
    }

    private func celebrate() {
        guard let rootLayer = layer else { return }
        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = 0.6
        pop.toValue = 1
        pop.stiffness = CGFloat(180.0 * animationSpeed * animationSpeed)
        pop.damping = CGFloat(12.0 * animationSpeed)
        pop.duration = max(0.6 / animationSpeed, pop.settlingDuration)
        iconLayer.add(pop, forKey: "success")

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        lastBurstCenter = center
        let colors: [NSColor] = [.systemPink, .systemYellow, .systemBlue, .systemGreen, .systemOrange]
        for index in 0..<24 {
            let particle = CALayer()
            particle.bounds = CGRect(x: 0, y: 0, width: 5, height: 8)
            particle.position = center
            particle.cornerRadius = 1
            effectiveAppearance.performAsCurrentDrawingAppearance {
                particle.backgroundColor = colors[index % colors.count].cgColor
            }
            particle.opacity = 0
            rootLayer.insertSublayer(particle, below: iconLayer)
            let angle = CGFloat(index) * .pi * 2 / 24
            let distance = iconSize * (0.48 + CGFloat(index % 4) * 0.11)
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = center
            move.toValue = CGPoint(
                x: center.x + cos(angle) * distance,
                y: center.y + sin(angle) * distance
            )
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.toValue = angle * 2
            let group = CAAnimationGroup()
            group.animations = [move, fade, spin]
            group.duration = 0.8 / animationSpeed
            group.timingFunction = CAMediaTimingFunction(name: .easeOut)
            particle.add(group, forKey: "confetti")
        }
    }
}

private struct OnboardPulseRingModifier: ViewModifier, Animatable {
    var progress: CGFloat

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(0.85 + 1.35 * progress)
            .opacity(progress > 0 ? 0.42 * (1 - Double(progress)) : 0)
    }
}

/// Restrained completion animation: green checkmark pops while two staggered halo rings expand.
public struct OnboardPulseCelebrationView: View {
    public let animationSpeed: Double
    public let size: CGFloat

    @State private var checkmarkScale: CGFloat = 0.6
    @State private var ringOneScale: CGFloat = 0.85
    @State private var ringOneOpacity: Double = 0.55
    @State private var ringTwoProgress: CGFloat = 0

    public init(animationSpeed: Double = 1.0, size: CGFloat = 64) {
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(Color(nsColor: .systemGreen), lineWidth: 2.5)
                .frame(width: size, height: size)
                .scaleEffect(ringOneScale)
                .opacity(ringOneOpacity)

            Circle()
                .stroke(Color(nsColor: .systemGreen), lineWidth: 2)
                .frame(width: size, height: size)
                .modifier(OnboardPulseRingModifier(progress: ringTwoProgress))

            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color(nsColor: .systemGreen))
                .frame(width: size, height: size)
                .scaleEffect(checkmarkScale)
        }
        .task {
            let speed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
            withAnimation(.spring(response: 0.45 / speed, dampingFraction: 0.62)) {
                checkmarkScale = 1.0
            }
            withAnimation(.easeOut(duration: 0.85 / speed)) {
                ringOneScale = 1.9
                ringOneOpacity = 0
            }
            try? await Task.sleep(for: .milliseconds(Int((160.0 / speed).rounded())))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.9 / speed)) {
                ringTwoProgress = 1
            }
        }
    }
}
