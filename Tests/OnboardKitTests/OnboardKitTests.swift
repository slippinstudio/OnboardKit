import AppKit
import Foundation
import SwiftUI
import Testing
@testable import OnboardKit

@Suite("OnboardKit Core Tests")
struct OnboardKitTests {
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

    @Test("Configuration clamps non-finite animation speeds to 0.25")
    func configurationHandlesNonFiniteAnimationSpeed() {
        #expect(OnboardConfiguration(animationSpeed: .nan).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: .infinity).effectiveAnimationSpeed == 0.25)
        #expect(OnboardConfiguration(animationSpeed: -.infinity).effectiveAnimationSpeed == 0.25)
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
