import AppKit
import Foundation
import Testing
@testable import OnboardKit

extension OnboardKitTests {
    @Test("Window controller guarantees mutually exclusive, non-reentrant callbacks and clamps steps")
    @MainActor
    func windowControllerLifecycle() {
        var completedCount = 0
        var dismissedCount = 0

        let steps = [
            OnboardStep.welcome(OnboardWelcomeContent(title: "Welcome", subtitle: "Intro")),
            OnboardStep.complete(OnboardCompleteContent(title: "Done", subtitle: "Ready"))
        ]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none),
            onCompleted: { completedCount += 1 },
            onDismissed: { dismissedCount += 1 }
        )

        // First lifecycle: dismiss
        controller.present(replayIntro: false)
        controller.selectStep(99)
        #expect(controller.currentStepIndex == 1)
        controller.selectStep(-5)
        #expect(controller.currentStepIndex == 0)
        controller.window?.close()
        #expect(dismissedCount == 1)
        #expect(completedCount == 0)

        // Second lifecycle: complete (twice to test reentrancy)
        controller.present(replayIntro: false)
        controller.finishFlow()
        controller.finishFlow()
        #expect(completedCount == 1)
        #expect(dismissedCount == 1)

        // Empty steps clamp back to 0
        controller.selectStep(1)
        #expect(controller.currentStepIndex == 1)
        controller.update(steps: [])
        #expect(controller.currentStepIndex == 0)
    }

    @Test("Window controller rotates presentationID, hides chrome during intro, and ignores close when hidden")
    @MainActor
    func windowControllerPresentationEdgeCases() {
        var dismissedCount = 0
        let steps = [
            OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub")),
            OnboardStep.complete(OnboardCompleteContent(title: "Done", subtitle: "Ready"))
        ]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .orbit, simulateReduceMotion: false),
            onDismissed: { dismissedCount += 1 }
        )

        controller.closeWindow()
        #expect(dismissedCount == 0)

        controller.present(replayIntro: true)
        let firstID = controller.presentationID
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            #expect(controller.window?.hasShadow == false)
        }

        controller.selectStep(1)
        controller.present(replayIntro: false)
        #expect(controller.currentStepIndex == 0)
        #expect(controller.presentationID != firstID)
        #expect(controller.window?.hasShadow == true)

        controller.window?.close()
        #expect(dismissedCount == 1)
    }

    @Test("Window controller contentView matches configured windowSize")
    @MainActor
    func windowControllerMatchesConfiguredContentSize() {
        let config = OnboardConfiguration(windowSize: CGSize(width: 420, height: 520), introStyle: .none)
        let controller = OnboardWindowController(
            steps: [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))],
            configuration: config
        )
        controller.present(replayIntro: false)
        controller.window?.layoutIfNeeded()
        #expect(controller.window?.contentView?.frame.size == config.windowSize)
        controller.window?.close()
    }

    @Test("Window controller closes active session even when window is hidden")
    @MainActor
    func windowControllerCloseWindowWorksWhenHidden() {
        var dismissedCount = 0
        let controller = OnboardWindowController(
            steps: [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))],
            configuration: OnboardConfiguration(introStyle: .none),
            onDismissed: { dismissedCount += 1 }
        )

        controller.present(replayIntro: false)
        controller.window?.orderOut(nil)
        controller.closeWindow()
        #expect(dismissedCount == 1)
    }

    @Test("Window controller supports synchronous re-present inside onDismissed")
    @MainActor
    func windowControllerRePresentInsideOnDismissed() async {
        @MainActor
        final class ControllerBox {
            var value: OnboardWindowController?
        }
        var dismissedCount = 0
        var firstID: UUID?
        var secondID: UUID?
        let box = ControllerBox()
        let controller = OnboardWindowController(
            steps: [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))],
            configuration: OnboardConfiguration(introStyle: .none),
            onDismissed: {
                dismissedCount += 1
                if dismissedCount == 1, let active = box.value {
                    active.present(replayIntro: false)
                    secondID = active.presentationID
                }
            }
        )
        box.value = controller

        controller.present(replayIntro: false)
        firstID = controller.presentationID
        controller.closeWindow()
        try? await Task.sleep(for: .milliseconds(20))
        #expect(dismissedCount == 1)
        #expect(secondID != nil && secondID != firstID)

        controller.closeWindow()
        #expect(dismissedCount == 2)
    }

    @Test("Window controller enables background dragging and restart resets flow without firing terminal callbacks")
    @MainActor
    func windowControllerDraggingAndRestart() {
        var stepChanges: [(Int, String)] = []
        var completedCount = 0
        var dismissedCount = 0
        let steps = [
            OnboardStep.welcome(OnboardWelcomeContent(title: "Welcome", subtitle: "Intro")),
            OnboardStep.complete(OnboardCompleteContent(title: "Done", subtitle: "Ready"))
        ]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .orbit, showsRestartButton: true, simulateReduceMotion: false),
            onStepChanged: { index, step in
                stepChanges.append((index, step.id))
            },
            onCompleted: { completedCount += 1 },
            onDismissed: { dismissedCount += 1 }
        )

        #expect(controller.window?.isMovableByWindowBackground == true)

        controller.present(replayIntro: false)
        controller.selectStep(1)
        controller.preferenceOverrides.toggleOverrides[OnboardPreferenceOverrideKey(stepID: "prefs", itemID: "launch")] = true
        controller.preferenceOverrides.pickerOverrides[OnboardPreferenceOverrideKey(stepID: "prefs", itemID: "channel")] = "beta"

        controller.restart()
        #expect(controller.currentStepIndex == 0)
        #expect(controller.preferenceOverrides.toggleOverrides.isEmpty)
        #expect(controller.preferenceOverrides.pickerOverrides.isEmpty)
        #expect(completedCount == 0)
        #expect(dismissedCount == 0)
        #expect(stepChanges.count == 1)
        #expect(stepChanges.first?.0 == 0)
        #expect(stepChanges.first?.1 == steps[0].id)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            #expect(controller.window?.hasShadow == false)
        }

        // Calling restart() while already at step 0 must not emit onStepChanged again.
        controller.restart()
        #expect(controller.currentStepIndex == 0)
        #expect(stepChanges.count == 1)

        controller.window?.close()
        #expect(dismissedCount == 1)

        // Calling restart() after the session has closed must not emit onStepChanged.
        controller.selectStep(1)
        controller.restart()
        #expect(stepChanges.count == 1)
    }

    @Test("Restart keeps chrome visible for introStyle none or simulateReduceMotion and handles empty steps")
    @MainActor
    func restartEdgeCases() {
        let steps = [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))]

        let noIntroController = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none, showsRestartButton: true)
        )
        noIntroController.present(replayIntro: false)
        noIntroController.restart()
        #expect(noIntroController.window?.hasShadow == true)
        noIntroController.window?.close()

        let reduceMotionController = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .orbit, showsRestartButton: true, simulateReduceMotion: true)
        )
        reduceMotionController.present(replayIntro: false)
        reduceMotionController.restart()
        #expect(reduceMotionController.window?.hasShadow == true)
        reduceMotionController.window?.close()

        let emptyController = OnboardWindowController(
            steps: [],
            configuration: OnboardConfiguration(introStyle: .none, showsRestartButton: true)
        )
        emptyController.present(replayIntro: false)
        emptyController.restart()
        #expect(emptyController.currentStepIndex == 0)
        emptyController.window?.close()
    }
}

extension OnboardKitTests {
    @Test("A busy session keeps its selected step and presentation when navigation is requested")
    @MainActor
    func busyNavigationLock() {
        var stepChanges = 0
        var completions = 0
        let steps = [
            OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Intro")),
            OnboardStep.complete(OnboardCompleteContent(title: "Finish", subtitle: "Ready"))
        ]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none),
            onStepChanged: { _, _ in stepChanges += 1 },
            onCompleted: { completions += 1 }
        )
        controller.present(replayIntro: false)
        defer { controller.closeWindow() }
        let presentationID = controller.presentationID
        controller.selectStep(1)
        controller.update(steps: steps, isBusy: true)

        controller.selectStep(0)
        controller.restart()
        controller.present()
        controller.finishFlow()

        #expect(controller.isBusy)
        #expect(controller.currentStepIndex == 1)
        #expect(controller.presentationID == presentationID)
        #expect(stepChanges == 0)
        #expect(completions == 0)

        controller.update(steps: steps)
        controller.restart()
        #expect(!controller.isBusy)
        #expect(controller.currentStepIndex == 0)
        #expect(stepChanges == 1)
    }

    @Test("Hosted navigation checks live session and task state and reports live steps")
    @MainActor
    func hostedNavigationUsesLiveState() {
        var changes: [(Int, OnboardStep)] = []
        var completions = 0
        let welcome = OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Intro"))
        var task = OnboardTaskItem(id: "setup", icon: .system("gear"), title: "Set up")
        let initialTasks = OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [task]))
        let complete = OnboardCompleteContent(title: "Finish", subtitle: "Ready")
        let initialSteps = [welcome, initialTasks, .complete(complete)]
        let controller = OnboardWindowController(
            steps: initialSteps,
            configuration: OnboardConfiguration(introStyle: .none),
            onStepChanged: { changes.append(($0, $1)) },
            onCompleted: { completions += 1 }
        )
        let navigate = controller.navigate
        navigate(.advance)
        #expect(changes.isEmpty)

        controller.present(replayIntro: false)
        defer { controller.closeWindow() }
        controller.selectStep(1)
        controller.update(steps: initialSteps, isBusy: true)
        navigate(.back)
        navigate(.advance)
        #expect(controller.currentStepIndex == 1)
        #expect(changes.isEmpty)

        task.isRequired = true
        let pendingTasks = OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [task]))
        let liveWelcome = OnboardStep.welcome(
            OnboardWelcomeContent(title: "Hi", subtitle: "Intro"), nextButtonTitle: "Updated Start"
        )
        let liveComplete = OnboardStep.complete(complete, nextButtonTitle: "Updated Finish")
        controller.update(steps: [liveWelcome, pendingTasks, liveComplete])
        navigate(.advance)
        #expect(controller.currentStepIndex == 1)
        #expect(changes.isEmpty)

        navigate(.back)
        #expect(controller.currentStepIndex == 0)
        #expect(changes.last?.0 == 0)
        #expect(changes.last?.1.nextButtonTitle == "Updated Start")

        controller.selectStep(1)
        task.status = .completed
        let readyTasks = OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [task]))
        controller.update(steps: [liveWelcome, readyTasks, liveComplete])
        navigate(.advance)
        #expect(controller.currentStepIndex == 2)
        #expect(changes.last?.0 == 2)
        #expect(changes.last?.1.nextButtonTitle == "Updated Finish")

        navigate(.advance)
        navigate(.advance)
        #expect(changes.count == 2)
        #expect(completions == 1)
    }

    @Test("Close requests honor default and custom policies in visible and hidden sessions")
    @MainActor
    func requestedClosePolicy() throws {
        var dismissed = 0
        var policyCalls: [Bool] = []
        let controller = OnboardWindowController(
            steps: [],
            configuration: OnboardConfiguration(introStyle: .none),
            onDismissed: { dismissed += 1 }
        )
        let window = try #require(controller.window)
        #expect(!window.styleMask.contains(.resizable))
        controller.requestClose()
        #expect(dismissed == 0)

        controller.present(replayIntro: false)
        #expect(window.isVisible)
        controller.update(steps: [], isBusy: true)
        controller.requestClose()
        #expect(dismissed == 0)

        controller.update(steps: [])
        controller.shouldClose = { busy in
            policyCalls.append(busy)
            return false
        }
        controller.requestClose()
        #expect(window.isVisible)
        #expect(policyCalls == [false])
        #expect(dismissed == 0)

        window.orderOut(nil)
        #expect(!window.isVisible)
        controller.requestClose()
        #expect(policyCalls == [false, false])
        #expect(dismissed == 0)

        controller.update(steps: [], isBusy: true)
        controller.shouldClose = { busy in
            policyCalls.append(busy)
            return true
        }
        controller.requestClose()
        controller.requestClose()
        #expect(policyCalls == [false, false, true])
        #expect(dismissed == 1)

        controller.update(steps: [])
        controller.shouldClose = nil
        controller.present(replayIntro: false)
        controller.requestClose()
        #expect(dismissed == 2)
    }

    @Test("Direct close and completion bypass policy and callbacks cannot terminate the same session twice")
    @MainActor
    func terminalCallbackReentrancy() {
        weak var active: OnboardWindowController?
        var dismissals = 0
        var completions = 0
        var policyCalls = 0
        let controller = OnboardWindowController(
            steps: [],
            configuration: OnboardConfiguration(introStyle: .none),
            onCompleted: {
                completions += 1
                active?.requestClose()
                active?.closeWindow()
                active?.finishFlow()
            },
            shouldClose: { _ in
                policyCalls += 1
                active?.requestClose()
                active?.closeWindow()
                return true
            },
            onDismissed: {
                dismissals += 1
                active?.requestClose()
                active?.closeWindow()
                active?.finishFlow()
            }
        )
        active = controller

        controller.present(replayIntro: false)
        controller.update(steps: [], isBusy: true)
        controller.closeWindow()
        #expect(dismissals == 1)
        #expect(completions == 0)
        #expect(policyCalls == 0)

        controller.update(steps: [])
        controller.present(replayIntro: false)
        controller.finishFlow()
        #expect(dismissals == 1)
        #expect(completions == 1)
        #expect(policyCalls == 0)

        controller.present(replayIntro: false)
        controller.requestClose()
        #expect(dismissals == 2)
        #expect(completions == 1)
        #expect(policyCalls == 1)
    }

    @Test("Updates keep the selected ID and prune removed preference controls")
    @MainActor
    func updatePreservesStepAndPreferences() {
        let welcome = OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Intro"))
        let launch = OnboardPreferenceItem.toggle(id: "launch", title: "Launch", isOn: false, onChange: { _ in })
        let alerts = OnboardPreferenceItem.toggle(id: "alerts", title: "Alerts", isOn: false, onChange: { _ in })
        let channel = OnboardPreferenceItem.picker(
            id: "channel", title: "Channel",
            options: [.init(id: "stable", title: "Stable"), .init(id: "beta", title: "Beta")],
            selection: "stable", onChange: { _ in }
        )
        let preferences = OnboardStep.preferences(
            OnboardPreferencesContent(title: "Preferences", subtitle: "", items: [launch, alerts, channel])
        )
        let extraPreferences = OnboardStep.preferences(
            id: "extra", OnboardPreferencesContent(title: "More", subtitle: "", items: [alerts])
        )
        let controller = OnboardWindowController(steps: [welcome, extraPreferences, preferences])
        controller.selectStep(2)

        let launchKey = OnboardPreferenceOverrideKey(stepID: preferences.id, itemID: launch.id)
        let alertsKey = OnboardPreferenceOverrideKey(stepID: preferences.id, itemID: alerts.id)
        let channelKey = OnboardPreferenceOverrideKey(stepID: preferences.id, itemID: channel.id)
        let removedStepKey = OnboardPreferenceOverrideKey(stepID: extraPreferences.id, itemID: alerts.id)
        controller.preferenceOverrides.toggleOverrides = [launchKey: true, alertsKey: true, removedStepKey: true]
        controller.preferenceOverrides.pickerOverrides = [channelKey: "beta"]

        controller.update(steps: [preferences, welcome, extraPreferences], isBusy: true)
        #expect(controller.currentStepIndex == 0)
        #expect(controller.isBusy)
        #expect(controller.preferenceOverrides.toggleOverrides.count == 3)
        #expect(controller.preferenceOverrides.pickerOverrides == [channelKey: "beta"])

        let trimmed = OnboardStep.preferences(
            OnboardPreferencesContent(title: "Preferences", subtitle: "", items: [launch, channel])
        )
        controller.update(steps: [welcome, trimmed])
        #expect(controller.currentStepIndex == 1)
        #expect(!controller.isBusy)
        #expect(controller.preferenceOverrides.toggleOverrides == [launchKey: true])
        #expect(controller.preferenceOverrides.pickerOverrides == [channelKey: "beta"])

        controller.update(steps: [welcome, extraPreferences])
        #expect(controller.currentStepIndex == 1)
        #expect(controller.preferenceOverrides.toggleOverrides.isEmpty)
        #expect(controller.preferenceOverrides.pickerOverrides.isEmpty)
        controller.update(steps: [welcome])
        #expect(controller.currentStepIndex == 0)
    }

    @Test("Updates prune an override when its picker option disappears")
    @MainActor
    func updatePrunesRemovedPickerOption() {
        let stable = OnboardPickerOption(id: "stable", title: "Stable")
        let beta = OnboardPickerOption(id: "beta", title: "Beta")
        func preferences(channelOptions: [OnboardPickerOption]) -> OnboardStep {
            .preferences(OnboardPreferencesContent(title: "Preferences", subtitle: "", items: [
                .picker(id: "channel", title: "Channel", options: channelOptions, selection: stable.id, onChange: { _ in }),
                .picker(id: "updates", title: "Updates", options: [stable, beta], selection: stable.id, onChange: { _ in })
            ]))
        }

        let initial = preferences(channelOptions: [stable, beta])
        let controller = OnboardWindowController(steps: [initial])
        let channel = OnboardPreferenceOverrideKey(stepID: initial.id, itemID: "channel")
        let updates = OnboardPreferenceOverrideKey(stepID: initial.id, itemID: "updates")
        controller.preferenceOverrides.pickerOverrides = [channel: beta.id, updates: beta.id]

        controller.update(steps: [initial])
        #expect(controller.preferenceOverrides.pickerOverrides == [channel: beta.id, updates: beta.id])

        controller.update(steps: [preferences(channelOptions: [stable])])
        #expect(controller.preferenceOverrides.pickerOverrides == [updates: beta.id])
    }
}
