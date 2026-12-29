import AppKit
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

struct OnboardReducedMotionIntroView: View {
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
