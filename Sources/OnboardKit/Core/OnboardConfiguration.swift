import AppKit
import CoreGraphics

/// Visual and behavioral configuration for an `OnboardKit` flow and window.
public struct OnboardConfiguration {
    public var appIcon: NSImage?
    public var windowSize: CGSize
    public var introStyle: OnboardIntroStyle
    public var celebrationStyle: OnboardCelebrationStyle
    public var transitionStyle: OnboardTransitionStyle
    public var showsStepIndicator: Bool
    public var showsRestartButton: Bool
    public var locale: OnboardLocale
    public var chromeCopy: OnboardChromeCopy?
    public var simulateReduceMotion: Bool
    public var animationSpeed: Double

    public init(
        appIcon: NSImage? = nil,
        windowSize: CGSize = CGSize(width: 420, height: 520),
        introStyle: OnboardIntroStyle = .orbit,
        celebrationStyle: OnboardCelebrationStyle = .confetti,
        transitionStyle: OnboardTransitionStyle = .fade,
        showsStepIndicator: Bool = true,
        showsRestartButton: Bool = false,
        locale: OnboardLocale = .system,
        chromeCopy: OnboardChromeCopy? = nil,
        simulateReduceMotion: Bool = false,
        animationSpeed: Double = 1.0
    ) {
        self.appIcon = appIcon
        self.windowSize = windowSize
        self.introStyle = introStyle
        self.celebrationStyle = celebrationStyle
        self.transitionStyle = transitionStyle
        self.showsStepIndicator = showsStepIndicator
        self.showsRestartButton = showsRestartButton
        self.locale = locale
        self.chromeCopy = chromeCopy
        self.simulateReduceMotion = simulateReduceMotion
        self.animationSpeed = animationSpeed
    }

    static func clampedAnimationSpeed(_ speed: Double) -> Double {
        speed.isFinite ? max(speed, 0.25) : 0.25
    }

    public var effectiveAnimationSpeed: Double {
        Self.clampedAnimationSpeed(animationSpeed)
    }

    public var resolvedCopy: OnboardChromeCopy {
        OnboardChromeCopy.resolved(for: locale, override: chromeCopy)
    }

    @MainActor
    public var resolvedAppIcon: NSImage {
        if let appIcon {
            return appIcon
        }
        return NSApp?.applicationIconImage ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }
}
