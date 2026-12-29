import Foundation
import SwiftUI
import Testing
@testable import OnboardKit

extension OnboardKitTests {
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

    @Test("Window controller preference override store clears on update")
    @MainActor
    func preferenceOverrideStoreClearsOnUpdate() {
        let steps = [OnboardStep.welcome(OnboardWelcomeContent(title: "Hi", subtitle: "Sub"))]
        let controller = OnboardWindowController(
            steps: steps,
            configuration: OnboardConfiguration(introStyle: .none)
        )
        let launchKey = OnboardPreferenceOverrideKey(stepID: "prefs", itemID: "launch")
        let channelKey = OnboardPreferenceOverrideKey(stepID: "prefs", itemID: "channel")
        controller.preferenceOverrides.toggleOverrides[launchKey] = true
        controller.preferenceOverrides.pickerOverrides[channelKey] = "beta"
        #expect(controller.preferenceOverrides.toggleOverrides[launchKey] == true)

        controller.update(steps: steps)
        #expect(controller.preferenceOverrides.toggleOverrides.isEmpty)
        #expect(controller.preferenceOverrides.pickerOverrides.isEmpty)
    }
}
