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

    func clear() {
        if !toggleOverrides.isEmpty {
            toggleOverrides.removeAll()
        }
        if !pickerOverrides.isEmpty {
            pickerOverrides.removeAll()
        }
    }
}

@MainActor
private final class OnboardWindowModel: ObservableObject {
    @Published var steps: [OnboardStep]
    @Published var configuration: OnboardConfiguration
    @Published var currentStepIndex: Int = 0
    @Published var replayIntroToken = UUID()
    @Published var replayCelebrationToken = UUID()
    @Published var isPresented = false
    @Published var playIntroOnPresent = true
    @Published var presentationID = UUID()
    let preferenceOverrides = OnboardPreferenceOverrideStore()

    init(steps: [OnboardStep], configuration: OnboardConfiguration) {
        self.steps = steps
        self.configuration = configuration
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
    private var didCompleteFlow = false
    private var isSessionActive = false
    private var isInWindowWillClose = false
    private var lastChromeVisible: Bool?
    private var shadowInvalidationTask: Task<Void, Never>?

    public var currentStepIndex: Int {
        model.currentStepIndex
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
        onDismissed: (@MainActor () -> Void)? = nil
    ) {
        self.model = OnboardWindowModel(steps: steps, configuration: configuration)
        self.onStepChanged = onStepChanged
        self.onCompleted = onCompleted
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
                onStepChanged: { [weak self] index, step in
                    self?.onStepChanged?(index, step)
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
        guard let window else { return }
        shadowInvalidationTask?.cancel()
        shadowInvalidationTask = nil
        isSessionActive = true
        didCompleteFlow = false
        model.preferenceOverrides.clear()
        model.currentStepIndex = 0
        model.playIntroOnPresent = replayIntro
        model.presentationID = UUID()
        if replayIntro {
            model.replayIntroToken = UUID()
        }
        let reduceMotion = model.configuration.simulateReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startsFrameless = replayIntro && model.configuration.introStyle != .none && !reduceMotion
        setWindowChromeVisible(!startsFrameless)
        model.isPresented = true
        window.setContentSize(model.configuration.windowSize)
        window.center()
        if isInWindowWillClose {
            // Defer re-ordering until AppKit finishes its ongoing close/orderOut pass.
            Task { @MainActor [weak self] in
                guard let self, self.isSessionActive, let window = self.window else { return }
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

    public func update(steps: [OnboardStep], configuration: OnboardConfiguration? = nil) {
        model.preferenceOverrides.clear()
        model.steps = steps
        if let configuration {
            let sizeChanged = configuration.windowSize != model.configuration.windowSize
            model.configuration = configuration
            if sizeChanged {
                window?.setContentSize(configuration.windowSize)
            }
        }
        model.currentStepIndex = steps.isEmpty ? 0 : min(max(model.currentStepIndex, 0), steps.count - 1)
    }

    public func selectStep(_ index: Int) {
        guard !model.steps.isEmpty else { return }
        model.currentStepIndex = min(max(index, 0), model.steps.count - 1)
    }

    public func restart() {
        guard isSessionActive else { return }
        model.preferenceOverrides.clear()
        let previousIndex = model.currentStepIndex
        model.currentStepIndex = 0
        if !model.steps.isEmpty, previousIndex != 0 {
            onStepChanged?(0, model.steps[0])
        }
        let reduceMotion = model.configuration.simulateReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startsFrameless = model.configuration.introStyle != .none && !reduceMotion
        setWindowChromeVisible(!startsFrameless)
        model.replayIntroToken = UUID()
    }

    public func replayIntro() {
        model.replayIntroToken = UUID()
    }

    public func replayCelebration() {
        model.replayCelebrationToken = UUID()
    }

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
            let delaySeconds = max(0.22, 0.42 / model.configuration.effectiveAnimationSpeed)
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
        guard isSessionActive else { return }
        isSessionActive = false
        didCompleteFlow = true
        model.isPresented = false
        window?.close()
        onCompleted?()
    }

    public func windowWillClose(_ notification: Notification) {
        shadowInvalidationTask?.cancel()
        shadowInvalidationTask = nil
        model.isPresented = false
        guard isSessionActive else {
            didCompleteFlow = false
            return
        }
        isSessionActive = false
        let wasCompleted = didCompleteFlow
        didCompleteFlow = false
        if !wasCompleted {
            isInWindowWillClose = true
            defer { isInWindowWillClose = false }
            onDismissed?()
        }
    }
}

private struct OnboardWindowHostView: View {
    @ObservedObject var model: OnboardWindowModel
    let onChromeVisibilityChanged: @MainActor (Bool) -> Void
    let onStepChanged: @MainActor (Int, OnboardStep) -> Void
    let onRestart: @MainActor () -> Void
    let onCompleted: @MainActor () -> Void

    var body: some View {
        if model.isPresented {
            OnboardFlowView(
                steps: model.steps,
                configuration: model.configuration,
                currentStepIndex: $model.currentStepIndex,
                replayIntroToken: model.replayIntroToken,
                replayCelebrationToken: model.replayCelebrationToken,
                showsCardChrome: true,
                isHostedInWindow: true,
                preferenceOverrides: model.preferenceOverrides,
                skipInitialIntro: !model.playIntroOnPresent,
                onWindowChromeVisibilityChanged: onChromeVisibilityChanged,
                onStepChanged: onStepChanged,
                onRestart: onRestart,
                onCompleted: onCompleted
            )
            .id(model.presentationID)
            .ignoresSafeArea()
        } else {
            EmptyView()
        }
    }
}
