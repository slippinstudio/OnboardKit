import Foundation

/// Opening animation style played before the first onboarding step appears.
public enum OnboardIntroStyle: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case liquidFocus
    case orbit
    case shatter
    case none

    public var id: String { rawValue }
}

/// Completion animation style played on the final step's checkmark badge.
public enum OnboardCelebrationStyle: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case confetti
    case pulse
    case none

    public var id: String { rawValue }
}

/// Transition style used when navigating forward or backward between steps.
public enum OnboardTransitionStyle: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case slideFade
    case fade

    public var id: String { rawValue }
}

/// Normalized permission status rendered inside `.permissions` steps.
/// Intentionally independent of `GrantKit` so host apps can map any status source.
public enum OnboardPermissionStatus: Equatable, Sendable {
    case checking
    case notGranted
    case requiresApproval
    case granted
    case denied(String?)
    case unavailable(String?)

    public var isGranted: Bool {
        if case .granted = self {
            return true
        }
        return false
    }
}

/// Manages one-time automatic onboarding presentation and suppression rules.
@MainActor
public final class OnboardPresentationStore {
    private let defaults: UserDefaults
    private let dismissedKey: String
    private var automaticPresentationAllowed = false
    private var receivedExternalAction = false

    public init(
        defaults: UserDefaults = .standard,
        dismissedKey: String = "onboarding.dismissed"
    ) {
        self.defaults = defaults
        self.dismissedKey = dismissedKey
    }

    public var isDismissed: Bool {
        defaults.bool(forKey: dismissedKey)
    }

    public var shouldPresentAutomatically: Bool {
        automaticPresentationAllowed && !isDismissed
    }

    public func prepareLaunch(isDefaultLaunch: Bool, isLoginItem: Bool) {
        automaticPresentationAllowed = isDefaultLaunch && !isLoginItem && !receivedExternalAction
    }

    public func suppressAutomaticPresentation() {
        receivedExternalAction = true
        automaticPresentationAllowed = false
    }

    public func markDismissed() {
        defaults.set(true, forKey: dismissedKey)
        automaticPresentationAllowed = false
    }

    public func reset() {
        defaults.removeObject(forKey: dismissedKey)
        receivedExternalAction = false
    }
}
