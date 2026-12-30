/// Host-reported state of a task in onboarding.
public enum OnboardTaskStatus: Equatable, Sendable {
    case pending
    case checking
    /// Pass nil for indeterminate progress. Finite values are displayed in the range 0...1.
    case running(progress: Double?)
    case completed
    case failed

    var clampedProgress: Double? {
        guard case .running(let progress) = self, let progress, progress.isFinite else { return nil }
        return min(max(progress, 0), 1)
    }
}

/// A host-owned action displayed alongside an onboarding task.
public struct OnboardTaskAction {
    public var title: String
    public var isEnabled: Bool
    public var perform: @MainActor () -> Void

    public init(_ title: String, isEnabled: Bool = true, perform: @escaping @MainActor () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.perform = perform
    }
}

/// Single row inside a `.tasks` step.
public struct OnboardTaskItem: Identifiable {
    public var id: String
    public var icon: OnboardIcon
    public var title: String
    public var detail: String?
    public var status: OnboardTaskStatus
    public var isRequired: Bool
    public var primaryAction: OnboardTaskAction?
    public var secondaryAction: OnboardTaskAction?

    public init(
        id: String,
        icon: OnboardIcon,
        title: String,
        detail: String? = nil,
        status: OnboardTaskStatus = .pending,
        isRequired: Bool = false,
        primaryAction: OnboardTaskAction? = nil,
        secondaryAction: OnboardTaskAction? = nil
    ) {
        self.id = id
        self.icon = icon
        self.title = title
        self.detail = detail
        self.status = status
        self.isRequired = isRequired
        self.primaryAction = primaryAction
        self.secondaryAction = secondaryAction
    }
}

/// Content for the `.tasks` step.
public struct OnboardTasksContent {
    public var title: String
    public var subtitle: String?
    public var items: [OnboardTaskItem]

    public init(title: String, subtitle: String? = nil, items: [OnboardTaskItem]) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
    }

    public var canContinue: Bool {
        items.allSatisfy { !$0.isRequired || $0.status == .completed }
    }
}
