import AppKit
import Combine
import SwiftUI

struct OnboardPreferenceOverrideKey: Hashable, Sendable {
    let stepID: String
    let itemID: String
}

@MainActor
final class OnboardPreferenceOverrideStore: ObservableObject {
    @Published var toggleOverrides: [OnboardPreferenceOverrideKey: Bool] = [:]
    @Published var pickerOverrides: [OnboardPreferenceOverrideKey: String] = [:]

    func prune(for steps: [OnboardStep]) {
        guard !toggleOverrides.isEmpty || !pickerOverrides.isEmpty else { return }

        var toggleKeys = Set<OnboardPreferenceOverrideKey>()
        var pickerOptions: [OnboardPreferenceOverrideKey: Set<String>] = [:]
        for step in steps {
            guard case .preferences(let content) = step.kind else { continue }
            for item in content.items {
                let key = OnboardPreferenceOverrideKey(stepID: step.id, itemID: item.id)
                switch item {
                case .toggle: toggleKeys.insert(key)
                case .picker(_, _, _, _, let options, _, _):
                    pickerOptions[key] = Set(options.map(\.id))
                }
            }
        }

        let toggles = toggleOverrides.filter { toggleKeys.contains($0.key) }
        let pickers = pickerOverrides.filter { pickerOptions[$0.key]?.contains($0.value) == true }
        if toggles != toggleOverrides { toggleOverrides = toggles }
        if pickers != pickerOverrides { pickerOverrides = pickers }
    }

    func clear() {
        if !toggleOverrides.isEmpty {
            toggleOverrides.removeAll()
        }
        if !pickerOverrides.isEmpty {
            pickerOverrides.removeAll()
        }
    }
}

private struct OnboardWindowState {
    var steps: [OnboardStep]
    var configuration: OnboardConfiguration
    var currentStepIndex = 0
    var isBusy = false
}

@MainActor
private final class OnboardWindowModel: ObservableObject {
    @Published var state: OnboardWindowState
    @Published var replayIntroToken = UUID()
    @Published var replayCelebrationToken = UUID()
    @Published var isPresented = false
    @Published var playIntroOnPresent = true
    @Published var presentationID = UUID()
    let preferenceOverrides = OnboardPreferenceOverrideStore()

    init(steps: [OnboardStep], configuration: OnboardConfiguration) {
        self.state = OnboardWindowState(steps: steps, configuration: configuration)
    }
}

/// Non-floating portrait onboarding window controller with transparent titlebar.
/// Keeps System Settings and `GrantKit`'s side-docked companion panel unobstructed during authorization.
@MainActor
public final class OnboardWindowController: NSWindowController, NSWindowDelegate {
    private let model: OnboardWindowModel
    private let onStepChanged: (@MainActor (Int, OnboardStep) -> Void)?
    private let onCompleted: (@MainActor () -> Void)?
    private let onDismissed: (@MainActor () -> Void)?
    private var isCheckingClose = false
    private var isSessionActive = false
    private var isInWindowWillClose = false
    private var lastChromeVisible: Bool?
    private var shadowInvalidationTask: Task<Void, Never>?

    /// Overrides the default close policy, which allows closing only when idle.
    public var shouldClose: (@MainActor (_ isBusy: Bool) -> Bool)?

    public var isBusy: Bool {
        model.state.isBusy
    }

    public var currentStepIndex: Int {
        model.state.currentStepIndex
    }

    var presentationID: UUID {
        model.presentationID
    }

    var preferenceOverrides: OnboardPreferenceOverrideStore {
        model.preferenceOverrides
    }

    public init(
        steps: [OnboardStep],
        configuration: OnboardConfiguration = OnboardConfiguration(),
        windowTitle: String = "",
        onStepChanged: (@MainActor (Int, OnboardStep) -> Void)? = nil,
        onCompleted: (@MainActor () -> Void)? = nil,
        shouldClose: (@MainActor (_ isBusy: Bool) -> Bool)? = nil,
        onDismissed: (@MainActor () -> Void)? = nil
    ) {
        self.model = OnboardWindowModel(steps: steps, configuration: configuration)
        self.onStepChanged = onStepChanged
        self.onCompleted = onCompleted
        self.shouldClose = shouldClose
        self.onDismissed = onDismissed

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: configuration.windowSize),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = windowTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]

        super.init(window: window)
        window.delegate = self
        shouldCascadeWindows = false

        let hostView = NSHostingView(
            rootView: OnboardWindowHostView(
                model: model,
                onChromeVisibilityChanged: { [weak self] visible in
                    self?.setWindowChromeVisible(visible)
                },
                onNavigate: { [weak self] action in
                    self?.navigate(action)
                },
                onRestart: { [weak self] in
                    self?.restart()
                },
                onCompleted: { [weak self] in
                    self?.finishFlow()
                }
            )
        )
        if #available(macOS 13.3, *) {
            hostView.safeAreaRegions = []
        }
        window.contentView = hostView
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        shadowInvalidationTask?.cancel()
    }

    public func present(replayIntro: Bool = true) {
        guard let window, !(isSessionActive && isBusy) else { return }
        shadowInvalidationTask?.cancel()
        shadowInvalidationTask = nil
        isSessionActive = true
        model.preferenceOverrides.clear()
        model.state.currentStepIndex = 0
        model.playIntroOnPresent = replayIntro
        model.presentationID = UUID()
        if replayIntro {
            model.replayIntroToken = UUID()
        }
        let reduceMotion = model.state.configuration.simulateReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startsFrameless = replayIntro && model.state.configuration.introStyle != .none && !reduceMotion
        setWindowChromeVisible(!startsFrameless)
        model.isPresented = true
        window.setContentSize(model.state.configuration.windowSize)
        window.center()
        if isInWindowWillClose {
            // Defer re-ordering until AppKit finishes its ongoing close/orderOut pass.
            let presentationID = model.presentationID
            Task { @MainActor [weak self] in
                guard let self, self.isSessionActive, self.model.presentationID == presentationID,
                      let window = self.window else { return }
                NSApp?.activate(ignoringOtherApps: true)
                self.showWindow(nil)
                window.makeKeyAndOrderFront(nil)
            }
        } else {
            NSApp?.activate(ignoringOtherApps: true)
            showWindow(nil)
            window.makeKeyAndOrderFront(nil)
        }
    }

    /// Re-activates the onboarding window (e.g., after `GrantKit` reports a permission was granted).
    public func bringToFront() {
        guard let window, window.isVisible else { return }
        NSApp?.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Updates host state while retaining the selected step and surviving preference controls.
    public func update(
        steps: [OnboardStep],
        isBusy: Bool = false,
        configuration: OnboardConfiguration? = nil
    ) {
        let oldState = model.state
        let previousID = oldState.steps.indices.contains(oldState.currentStepIndex)
            ? oldState.steps[oldState.currentStepIndex].id
            : nil
        let index = steps.firstIndex { $0.id == previousID }
            ?? min(oldState.currentStepIndex, max(steps.count - 1, 0))
        let configuration = configuration ?? oldState.configuration
        model.state = OnboardWindowState(
            steps: steps, configuration: configuration, currentStepIndex: index, isBusy: isBusy
        )
        model.preferenceOverrides.prune(for: steps)
        if configuration.windowSize != oldState.configuration.windowSize {
            window?.setContentSize(configuration.windowSize)
        }
    }

    public func selectStep(_ index: Int) {
        guard !isBusy, !model.state.steps.isEmpty else { return }
        model.state.currentStepIndex = min(max(index, 0), model.state.steps.count - 1)
    }

    func navigate(_ action: OnboardNavigationAction) {
        let state = model.state
        let index = state.currentStepIndex
        guard isSessionActive, !state.isBusy, state.steps.indices.contains(index) else { return }

        let step = state.steps[index]
        let destination: Int
        switch action {
        case .back:
            guard index > 0, !step.isComplete else { return }
            destination = index - 1
        case .advance:
            guard step.canContinue else { return }
            if step.isComplete || index == state.steps.count - 1 {
                finishFlow()
                return
            }
            destination = index + 1
        }

        model.state.currentStepIndex = destination
        onStepChanged?(destination, state.steps[destination])
    }

    public func restart() {
        guard isSessionActive, !isBusy else { return }
        model.preferenceOverrides.clear()
        let previousIndex = model.state.currentStepIndex
        model.state.currentStepIndex = 0
        let reduceMotion = model.state.configuration.simulateReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startsFrameless = model.state.configuration.introStyle != .none && !reduceMotion
        setWindowChromeVisible(!startsFrameless)
        model.replayIntroToken = UUID()
        if previousIndex != 0 {
            onStepChanged?(0, model.state.steps[0])
        }
    }

    public func replayIntro() {
        model.replayIntroToken = UUID()
    }

    public func replayCelebration() {
        model.replayCelebrationToken = UUID()
    }

    /// Requests the same close check as the window's close button.
    public func requestClose() {
        guard isSessionActive, !isCheckingClose else { return }
        window?.performClose(nil)
    }

    /// Closes the current session directly, bypassing the close policy.
    public func closeWindow() {
        guard isSessionActive, let window else { return }
        window.close()
    }

    private func setWindowChromeVisible(_ visible: Bool) {
        guard let window, lastChromeVisible != visible else { return }
        lastChromeVisible = visible
        shadowInvalidationTask?.cancel()
        shadowInvalidationTask = nil
        let buttons: [NSButton?] = [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton)
        ]
        window.hasShadow = visible
        if visible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                for button in buttons {
                    button?.animator().alphaValue = 1
                }
            }
            let delaySeconds = max(0.22, 0.42 / model.state.configuration.effectiveAnimationSpeed)
            let delayMs = Int((delaySeconds * 1000).rounded())
            shadowInvalidationTask = Task { @MainActor [weak window] in
                try? await Task.sleep(for: .milliseconds(delayMs))
                guard !Task.isCancelled else { return }
                window?.invalidateShadow()
            }
        } else {
            for button in buttons {
                button?.alphaValue = 0
            }
        }
    }

    func finishFlow() {
        guard isSessionActive, !isBusy else { return }
        isSessionActive = false
        model.isPresented = false
        window?.close()
        onCompleted?()
    }

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !isCheckingClose else { return false }
        guard let shouldClose else { return !isBusy }

        let wasActive = isSessionActive
        let presentationID = model.presentationID
        isCheckingClose = true
        defer { isCheckingClose = false }
        let allowed = shouldClose(isBusy)
        // A host can close or replace the session synchronously from its policy.
        return allowed && isSessionActive == wasActive && model.presentationID == presentationID
    }

    public func windowWillClose(_ notification: Notification) {
        shadowInvalidationTask?.cancel()
        shadowInvalidationTask = nil
        model.isPresented = false
        guard isSessionActive else { return }

        isSessionActive = false
        let wasClosing = isInWindowWillClose
        isInWindowWillClose = true
        defer { isInWindowWillClose = wasClosing }
        onDismissed?()
    }
}

private struct OnboardWindowHostView: View {
    @ObservedObject var model: OnboardWindowModel
    let onChromeVisibilityChanged: @MainActor (Bool) -> Void
    let onNavigate: @MainActor (OnboardNavigationAction) -> Void
    let onRestart: @MainActor () -> Void
    let onCompleted: @MainActor () -> Void

    var body: some View {
        if model.isPresented {
            OnboardFlowView(
                steps: model.state.steps,
                configuration: model.state.configuration,
                currentStepIndex: $model.state.currentStepIndex,
                replayIntroToken: model.replayIntroToken,
                replayCelebrationToken: model.replayCelebrationToken,
                showsCardChrome: true,
                isHostedInWindow: true,
                preferenceOverrides: model.preferenceOverrides,
                skipInitialIntro: !model.playIntroOnPresent,
                onHostedNavigation: onNavigate,
                onWindowChromeVisibilityChanged: onChromeVisibilityChanged,
                onRestart: onRestart,
                isBusy: model.state.isBusy,
                onCompleted: onCompleted
            )
            .id(model.presentationID)
            .ignoresSafeArea()
        } else {
            EmptyView()
        }
    }
}
