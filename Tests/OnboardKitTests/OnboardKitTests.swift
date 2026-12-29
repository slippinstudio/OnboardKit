import AppKit
import Foundation
import SwiftUI
import Testing
@testable import OnboardKit

@Suite("OnboardKit Core Tests")
struct OnboardKitTests {
    private func makeIsolatedDefaults() -> (UserDefaults, String) {
        let suiteName = "studio.slippindylan.OnboardKitTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    @Test("Presentation store gates automatic display by launch flags and dismissal")
    @MainActor
    func presentationStoreLifecycle() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = OnboardPresentationStore(defaults: defaults, dismissedKey: "test.dismissed")
        #expect(!store.shouldPresentAutomatically)

        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        #expect(store.shouldPresentAutomatically)

        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: true)
        #expect(!store.shouldPresentAutomatically)

        store.prepareLaunch(isDefaultLaunch: false, isLoginItem: false)
        #expect(!store.shouldPresentAutomatically)

        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        store.suppressAutomaticPresentation()
        #expect(!store.shouldPresentAutomatically)

        // Reset restores eligibility after suppression
        store.reset()
        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        #expect(store.shouldPresentAutomatically)

        store.markDismissed()
        #expect(store.isDismissed)
        #expect(!store.shouldPresentAutomatically)

        // Re-preparing launch does not override dismissal
        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        #expect(!store.shouldPresentAutomatically)

        store.reset()
        #expect(!store.isDismissed)
        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        #expect(store.shouldPresentAutomatically)
    }

    @Test("Permissions step blocks continuation only when required permissions are missing and skip is disabled")
    @MainActor
    func permissionsCanContinueLogic() {
        let requiredPending = OnboardPermissionItem(
            id: "fda",
            systemImage: "internaldrive.fill",
            title: "Full Disk Access",
            description: "Needed to read messages.",
            isRequired: true,
            status: .notGranted,
            onRequest: {}
        )
        let optionalPending = OnboardPermissionItem(
            id: "ax",
            systemImage: "hand.raised.fill",
            title: "Accessibility",
            description: "Optional auto-paste.",
            isRequired: false,
            status: .notGranted,
            onRequest: {}
        )
        let requiredGranted = OnboardPermissionItem(
            id: "fda",
            systemImage: "internaldrive.fill",
            title: "Full Disk Access",
            description: "Needed to read messages.",
            isRequired: true,
            status: .granted,
            onRequest: {}
        )

        let strictBlocked = OnboardStep.permissions(
            OnboardPermissionsContent(
                title: "Permissions",
                subtitle: "Required",
                items: [requiredPending, optionalPending],
                allowsContinueWithoutRequired: false
            )
        )
        #expect(!strictBlocked.canContinue)

        let strictSatisfied = OnboardStep.permissions(
            OnboardPermissionsContent(
                title: "Permissions",
                subtitle: "Required",
                items: [requiredGranted, optionalPending],
                allowsContinueWithoutRequired: false
            )
        )
        #expect(strictSatisfied.canContinue)

        let skippable = OnboardStep.permissions(
            OnboardPermissionsContent(
                title: "Permissions",
                subtitle: "Optional",
                items: [requiredPending, optionalPending],
                allowsContinueWithoutRequired: true
            )
        )
        #expect(skippable.canContinue)
    }

    @Test("Locale and chrome copy override behave as expected")
    func localeAndChromeCopy() {
        let zhCopy = OnboardChromeCopy.resolved(for: .zhHans)
        #expect(zhCopy.start == "开始设置")
        #expect(zhCopy.finish == "开始使用")
        #expect(zhCopy.restart == "重来")
        #expect(zhCopy.stepCounter(current: 2, total: 4) == "第 2 / 4 步")

        let enCopy = OnboardChromeCopy.resolved(for: .en)
        #expect(enCopy.start == "Get Started")
        #expect(enCopy.finish == "Start Using")
        #expect(enCopy.restart == "Restart")
        #expect(enCopy.stepCounter(current: 2, total: 4) == "Step 2 of 4")

        let customCopy = OnboardChromeCopy(
            back: "Zurück",
            next: "Weiter",
            start: "Los geht’s",
            finish: "Fertig",
            grant: "Erlauben",
            granted: "Erlaubt",
            pendingApproval: "Warten",
            denied: "Abgelehnt",
            checking: "Prüfen",
            unavailable: "Nicht verfügbar",
            requiredBadge: "Erforderlich",
            optionalBadge: "Optional",
            restart: "Neu starten",
            stepCounterFormat: { current, total in "Schritt \(current)/\(total)" }
        )
        let resolvedCustom = OnboardChromeCopy.resolved(for: .en, override: customCopy)
        #expect(resolvedCustom.start == "Los geht’s")
        #expect(resolvedCustom.restart == "Neu starten")
        #expect(resolvedCustom.stepCounter(current: 1, total: 3) == "Schritt 1/3")
    }

    @Test("Permission status isGranted reflects only granted state")
    func permissionStatusIsGranted() {
        #expect(OnboardPermissionStatus.granted.isGranted)
        #expect(!OnboardPermissionStatus.notGranted.isGranted)
        #expect(!OnboardPermissionStatus.checking.isGranted)
        #expect(!OnboardPermissionStatus.requiresApproval.isGranted)
        #expect(!OnboardPermissionStatus.denied("Denied").isGranted)
        #expect(!OnboardPermissionStatus.unavailable("Unavailable").isGranted)
    }

    @Test("Configuration defaults align with standard portrait card dimensions and animations")
    func configurationDefaults() {
        let config = OnboardConfiguration()
        #expect(config.windowSize == CGSize(width: 420, height: 520))
        #expect(config.introStyle == .orbit)
        #expect(config.celebrationStyle == .confetti)
        #expect(config.transitionStyle == .fade)
        #expect(config.showsStepIndicator)
        #expect(!config.showsRestartButton)
        #expect(!config.simulateReduceMotion)
        #expect(config.animationSpeed == 1.0)
        #expect(config.effectiveAnimationSpeed == 1.0)
    }

    @Test("Configuration clamps animation speed floor to 0.25")
    func configurationClampsAnimationSpeed() {
        #expect(OnboardConfiguration(animationSpeed: 0).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: -1).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: 0.1).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: 1.5).effectiveAnimationSpeed == 1.5)
    }

    @Test("Presentation store honors suppression called before prepareLaunch")
    @MainActor
    func presentationStoreEarlySuppression() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = OnboardPresentationStore(defaults: defaults, dismissedKey: "test.early")
        store.suppressAutomaticPresentation()
        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        #expect(!store.shouldPresentAutomatically)
    }

    @Test("Step contracts handle custom gating, optional permissions, and complete button titles")
    @MainActor
    func stepContracts() {
        let blockedCustom = OnboardStep.custom(
            id: "custom",
            OnboardCustomContent(canContinue: false) { EmptyView() }
        )
        #expect(!blockedCustom.canContinue)

        let optionalOnly = OnboardStep.permissions(
            OnboardPermissionsContent(
                title: "Optional",
                subtitle: "No required items",
                items: [
                    OnboardPermissionItem(
                        id: "ax",
                        systemImage: "hand.raised.fill",
                        title: "Accessibility",
                        description: "Optional.",
                        isRequired: false,
                        status: .notGranted,
                        onRequest: {}
                    )
                ],
                allowsContinueWithoutRequired: false
            )
        )
        #expect(optionalOnly.canContinue)

        let directComplete = OnboardStep(
            id: "done",
            kind: .complete(
                OnboardCompleteContent(
                    title: "Done",
                    subtitle: "Ready",
                    primaryButtonTitle: "Done"
                )
            )
        )
        if case .complete(let content) = directComplete.kind {
            #expect(content.primaryButtonTitle == "Done")
        } else {
            Issue.record("Expected complete step")
        }
    }

    @Test("OnboardFlowView uses a stable default replay token across initializations")
    @MainActor
    func flowViewDefaultReplayTokenIsStable() {
        let steps = [
            OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))
        ]
        var index = 0
        let binding = Binding(get: { index }, set: { index = $0 })
        let first = OnboardFlowView(steps: steps, currentStepIndex: binding, onCompleted: {})
        let second = OnboardFlowView(steps: steps, currentStepIndex: binding, onCompleted: {})
        #expect(first.replayIntroToken == second.replayIntroToken)
        #expect(first.replayCelebrationToken == second.replayCelebrationToken)
        #expect(first.replayIntroToken == OnboardFlowView.defaultReplayToken)
    }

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

    @Test("Confetti host view waits for non-zero layout before bursting at center")
    @MainActor
    func confettiHostViewWaitsForLayout() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let host = OnboardConfettiHostView(frame: .zero, animationSpeed: 1.0, iconSize: 64)
        window.contentView?.addSubview(host)
        #expect(host.lastBurstCenter == nil)

        host.frame = NSRect(x: 0, y: 0, width: 64, height: 64)
        host.layoutSubtreeIfNeeded()
        #expect(host.lastBurstCenter == CGPoint(x: 32, y: 32))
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

    @Test("MainActor callbacks accept store method references directly under Swift 6")
    @MainActor
    func mainActorCallbackMethodReferences() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = OnboardPresentationStore(defaults: defaults, dismissedKey: "test.swift6")
        let steps = [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))]

        let _ = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none),
            onCompleted: store.markDismissed,
            onDismissed: store.markDismissed
        )

        var index = 0
        let binding = Binding(get: { index }, set: { index = $0 })
        let _ = OnboardFlowView(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none),
            currentStepIndex: binding,
            onCompleted: store.markDismissed
        )
    }

    @Test("Intro host views cancel cleanly without firing completion")
    @MainActor
    func introHostViewsCancelCleanly() async {
        let icon = NSImage(size: NSSize(width: 64, height: 64))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 520),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )

        var shatterCompleted = false
        let shatter = OnboardShatterHostView(image: icon, reduceMotion: false, animationSpeed: 10.0)
        shatter.frame = NSRect(x: 0, y: 0, width: 420, height: 520)
        shatter.play(onRevealSurface: nil) { shatterCompleted = true }
        window.contentView?.addSubview(shatter)
        shatter.layoutSubtreeIfNeeded()
        shatter.cancel()

        var orbitCompleted = false
        let orbit = OnboardOrbitHostView(image: icon, reduceMotion: false, animationSpeed: 10.0)
        orbit.frame = NSRect(x: 0, y: 0, width: 420, height: 520)
        orbit.play(onRevealSurface: nil) { orbitCompleted = true }
        window.contentView?.addSubview(orbit)
        orbit.layoutSubtreeIfNeeded()
        orbit.cancel()

        try? await Task.sleep(for: .milliseconds(250))
        #expect(!shatterCompleted)
        #expect(!orbitCompleted)
    }

    @Test("Intro host view recovers and completes once after detach and reattach")
    @MainActor
    func introHostViewRecoversAfterDetachAndReattach() async {
        let icon = NSImage(size: NSSize(width: 64, height: 64))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 520),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )

        var completionCount = 0
        let orbit = OnboardOrbitHostView(image: icon, reduceMotion: false, animationSpeed: 10.0)
        orbit.frame = NSRect(x: 0, y: 0, width: 420, height: 520)
        orbit.play(onRevealSurface: nil) { completionCount += 1 }
        window.contentView?.addSubview(orbit)
        orbit.layoutSubtreeIfNeeded()

        orbit.removeFromSuperview()
        window.contentView?.addSubview(orbit)
        orbit.layoutSubtreeIfNeeded()

        for _ in 0..<50 where completionCount == 0 {
            try? await Task.sleep(for: .milliseconds(30))
        }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(completionCount == 1)
    }

    @Test("Configuration clamps non-finite animation speeds to 0.25")
    func configurationHandlesNonFiniteAnimationSpeed() {
        #expect(OnboardConfiguration(animationSpeed: .nan).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: .infinity).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: -.infinity).effectiveAnimationSpeed == 0.25)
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

    @Test("Shatter host view completes exactly once")
    @MainActor
    func shatterHostViewCompletesOnce() async {
        let icon = NSImage(size: NSSize(width: 64, height: 64))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 520),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )

        var completionCount = 0
        let shatter = OnboardShatterHostView(image: icon, reduceMotion: false, animationSpeed: 10.0)
        shatter.frame = NSRect(x: 0, y: 0, width: 420, height: 520)
        shatter.play(onRevealSurface: nil) { completionCount += 1 }
        window.contentView?.addSubview(shatter)
        shatter.layoutSubtreeIfNeeded()

        for _ in 0..<50 where completionCount == 0 {
            try? await Task.sleep(for: .milliseconds(30))
        }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(completionCount == 1)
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

    @Test("Window controller preference override store clears on update")
    @MainActor
    func preferenceOverrideStoreClearsOnUpdate() {
        let steps = [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none)
        )
        controller.preferenceOverrides.toggleOverrides["prefs::launch"] = true
        controller.preferenceOverrides.pickerOverrides["prefs::channel"] = "beta"
        #expect(controller.preferenceOverrides.toggleOverrides["prefs::launch"] == true)

        controller.update(steps: steps)
        #expect(controller.preferenceOverrides.toggleOverrides.isEmpty)
        #expect(controller.preferenceOverrides.pickerOverrides.isEmpty)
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
        controller.preferenceOverrides.toggleOverrides["prefs::launch"] = true
        controller.preferenceOverrides.pickerOverrides["prefs::channel"] = "beta"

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

    @Test("OnboardFlowView forwards custom onRestart callback")
    @MainActor
    func flowViewCustomOnRestartCallback() {
        var restartCount = 0
        var index = 0
        let binding = Binding(get: { index }, set: { index = $0 })
        let view = OnboardFlowView(
            steps: [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))],
            configuration: OnboardConfiguration(showsRestartButton: true),
            currentStepIndex: binding,
            onRestart: { restartCount += 1 },
            onCompleted: {}
        )
        view.onRestart?()
        #expect(restartCount == 1)
    }

    @Test("Resolves all 8 languages and regional variants from preferred languages")
    func resolvesPreferredLanguagesAccurately() {
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["en-US"]) == .en)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-Hans-CN"]) == .zhHans)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-CN"]) == .zhHans)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-SG"]) == .zhHans)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh"]) == .zhHans)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-Hant-TW"]) == .zhHant)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-TW"]) == .zhHant)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-HK"]) == .zhHant)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-MO"]) == .zhHant)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["ja-JP"]) == .ja)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["ko-KR"]) == .ko)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["de-AT"]) == .de)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["fr-CA"]) == .fr)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["es-MX"]) == .es)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["nl-NL", "ko-KR"]) == .ko)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["sv-SE"]) == .en)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: []) == .en)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["ZH_TW"]) == .zhHant)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["fr_CA"]) == .fr)
        #expect(OnboardLocale.resolveLanguage(preferredLanguages: ["zh-Hant-SG"]) == .zhHant)
    }

    @Test("Resolves non-empty chrome copy across all 8 concrete locales")
    func resolvesChromeCopyAcrossAllEightLocales() {
        for language in OnboardLanguage.allCases {
            let locale = language.locale
            let copy = OnboardChromeCopy.resolved(for: locale)
            #expect(!locale.displayName(in: locale).isEmpty)
            #expect(!copy.back.isEmpty)
            #expect(!copy.next.isEmpty)
            #expect(!copy.start.isEmpty)
            #expect(!copy.finish.isEmpty)
            #expect(!copy.grant.isEmpty)
            #expect(!copy.granted.isEmpty)
            #expect(!copy.pendingApproval.isEmpty)
            #expect(!copy.denied.isEmpty)
            #expect(!copy.checking.isEmpty)
            #expect(!copy.unavailable.isEmpty)
            #expect(!copy.requiredBadge.isEmpty)
            #expect(!copy.optionalBadge.isEmpty)
            #expect(!copy.restart.isEmpty)
            #expect(copy.stepCounter(current: 2, total: 5).contains("2"))
            #expect(copy.stepCounter(current: 2, total: 5).contains("5"))
        }
    }
}
