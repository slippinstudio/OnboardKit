import AppKit
import SwiftUI

/// A row icon supplied as an SF Symbol or a host-owned image.
public enum OnboardIcon {
    case system(String, tint: Color? = nil)
    case image(NSImage)
}

/// Content for the `.welcome` step.
public struct OnboardWelcomeContent {
    public var title: String
    public var subtitle: String
    public var badge: String?
    public var icon: NSImage?

    public init(
        title: String,
        subtitle: String,
        badge: String? = nil,
        icon: NSImage? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.icon = icon
    }
}

/// Single feature highlight row inside a `.highlights` step.
public struct OnboardHighlightItem: Identifiable {
    public var id: String
    public var icon: OnboardIcon
    public var title: String
    public var description: String

    public init(
        id: String,
        icon: OnboardIcon,
        title: String,
        description: String
    ) {
        self.id = id
        self.icon = icon
        self.title = title
        self.description = description
    }
}

/// Content for the `.highlights` step.
public struct OnboardHighlightsContent {
    public var title: String
    public var subtitle: String
    public var items: [OnboardHighlightItem]
    public var footnote: String?

    public init(
        title: String,
        subtitle: String,
        items: [OnboardHighlightItem],
        footnote: String? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.footnote = footnote
    }
}

/// Single permission row inside a `.permissions` step.
public struct OnboardPermissionItem: Identifiable {
    public var id: String
    public var icon: OnboardIcon
    public var title: String
    public var description: String
    public var isRequired: Bool
    public var status: OnboardPermissionStatus
    public var actionTitle: String?
    public var onRequest: @MainActor () -> Void

    public init(
        id: String,
        icon: OnboardIcon,
        title: String,
        description: String,
        isRequired: Bool = false,
        status: OnboardPermissionStatus,
        actionTitle: String? = nil,
        onRequest: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.icon = icon
        self.title = title
        self.description = description
        self.isRequired = isRequired
        self.status = status
        self.actionTitle = actionTitle
        self.onRequest = onRequest
    }
}

/// Content for the `.permissions` step.
public struct OnboardPermissionsContent {
    public var title: String
    public var subtitle: String
    public var items: [OnboardPermissionItem]
    public var allowsContinueWithoutRequired: Bool
    public var onRefresh: (@MainActor () -> Void)?

    public init(
        title: String,
        subtitle: String,
        items: [OnboardPermissionItem],
        allowsContinueWithoutRequired: Bool = true,
        onRefresh: (@MainActor () -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.allowsContinueWithoutRequired = allowsContinueWithoutRequired
        self.onRefresh = onRefresh
    }

    public var canContinue: Bool {
        if allowsContinueWithoutRequired {
            return true
        }
        return items.filter(\.isRequired).allSatisfy(\.status.isGranted)
    }
}

/// Picker option used by `OnboardPreferenceItem.picker`.
public struct OnboardPickerOption: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// Single preference control inside a `.preferences` step.
public enum OnboardPreferenceItem: Identifiable {
    case toggle(
        id: String,
        systemImage: String? = nil,
        title: String,
        subtitle: String? = nil,
        isOn: Bool,
        onChange: @MainActor (Bool) -> Void
    )
    case picker(
        id: String,
        systemImage: String? = nil,
        title: String,
        subtitle: String? = nil,
        options: [OnboardPickerOption],
        selection: String,
        onChange: @MainActor (String) -> Void
    )

    public var id: String {
        switch self {
        case .toggle(let id, _, _, _, _, _),
             .picker(let id, _, _, _, _, _, _):
            return id
        }
    }
}

/// Content for the `.preferences` step.
public struct OnboardPreferencesContent {
    public var title: String
    public var subtitle: String
    public var items: [OnboardPreferenceItem]

    public init(
        title: String,
        subtitle: String,
        items: [OnboardPreferenceItem]
    ) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
    }
}

/// Content for the `.complete` step.
public struct OnboardCompleteContent {
    public var title: String
    public var subtitle: String
    public var primaryButtonTitle: String?
    public var celebration: OnboardCelebrationStyle?

    public init(
        title: String,
        subtitle: String,
        primaryButtonTitle: String? = nil,
        celebration: OnboardCelebrationStyle? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.primaryButtonTitle = primaryButtonTitle
        self.celebration = celebration
    }
}

/// Escape hatch for host-specific onboarding steps (e.g., environment installers).
public struct OnboardCustomContent {
    public var title: String?
    public var subtitle: String?
    public var canContinue: Bool
    public var content: @MainActor () -> AnyView

    public init<V: View>(
        title: String? = nil,
        subtitle: String? = nil,
        canContinue: Bool = true,
        @ViewBuilder content: @escaping @MainActor () -> V
    ) {
        self.title = title
        self.subtitle = subtitle
        self.canContinue = canContinue
        self.content = { AnyView(content()) }
    }
}

/// Composable step payload.
public enum OnboardStepKind {
    case welcome(OnboardWelcomeContent)
    case highlights(OnboardHighlightsContent)
    case permissions(OnboardPermissionsContent)
    case preferences(OnboardPreferencesContent)
    case tasks(OnboardTasksContent)
    case complete(OnboardCompleteContent)
    case custom(OnboardCustomContent)
}

/// A single composable step in an `OnboardKit` flow.
public struct OnboardStep: Identifiable {
    public let id: String
    public let kind: OnboardStepKind
    public let nextButtonTitle: String?

    public init(id: String, kind: OnboardStepKind, nextButtonTitle: String? = nil) {
        self.id = id
        self.kind = kind
        self.nextButtonTitle = nextButtonTitle
    }

    public var isWelcome: Bool {
        if case .welcome = kind { return true }
        return false
    }

    public var isComplete: Bool {
        if case .complete = kind { return true }
        return false
    }

    public var canContinue: Bool {
        switch kind {
        case .permissions(let content):
            return content.canContinue
        case .tasks(let content):
            return content.canContinue
        case .custom(let content):
            return content.canContinue
        case .welcome, .highlights, .preferences, .complete:
            return true
        }
    }

    public static func welcome(
        id: String = "welcome",
        _ content: OnboardWelcomeContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .welcome(content), nextButtonTitle: nextButtonTitle)
    }

    public static func highlights(
        id: String = "highlights",
        _ content: OnboardHighlightsContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .highlights(content), nextButtonTitle: nextButtonTitle)
    }

    public static func permissions(
        id: String = "permissions",
        _ content: OnboardPermissionsContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .permissions(content), nextButtonTitle: nextButtonTitle)
    }

    public static func preferences(
        id: String = "preferences",
        _ content: OnboardPreferencesContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .preferences(content), nextButtonTitle: nextButtonTitle)
    }

    public static func tasks(
        id: String = "tasks",
        _ content: OnboardTasksContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .tasks(content), nextButtonTitle: nextButtonTitle)
    }

    public static func complete(
        id: String = "complete",
        _ content: OnboardCompleteContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .complete(content), nextButtonTitle: nextButtonTitle ?? content.primaryButtonTitle)
    }

    public static func custom(
        id: String,
        _ content: OnboardCustomContent,
        nextButtonTitle: String? = nil
    ) -> OnboardStep {
        OnboardStep(id: id, kind: .custom(content), nextButtonTitle: nextButtonTitle)
    }
}
