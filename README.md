# OnboardKit

Composable, animated macOS onboarding flow and welcome window kit for Swift.

> [!NOTE]
> `OnboardKit` has **zero external dependencies** (not even `GrantKit`). It targets macOS 13 through macOS 27+, builds cleanly under Swift 6.0 strict concurrency (Xcode 16.0–27), and adapts automatically between bordered controls on macOS 13–15 and native Liquid Glass capsules on macOS 26+.

## Features

- **Portrait card aesthetic**: Fixed-size `420 × 520` transparent-titlebar card with generous padding, hero typography, capsule navigation buttons, and an animated progress indicator.
- **Composable steps**: Pick 1 to N steps in any order—`.welcome`, `.highlights`, `.permissions`, `.preferences`, `.tasks`, `.custom`, and `.complete`. Single-step flows automatically hide step dots and the Back button.
- **Modular animations**:
  - **Intro**: `.orbit` (default, converging orbital rings), `.liquidFocus` (depth pull-focus with icon-masked sheen), `.shatter` (4×4 shard burst), or `.none`.
  - **Transitions**: `.fade` (default) or `.slideFade` (direction-aware).
  - **Celebration**: `.confetti` (default, spring checkmark + 24 radiating particles), `.pulse` (staggered halo rings), or `.none`.
  - Every animation respects macOS `Reduce Motion` automatically.
- **Launch persistence**: `OnboardPresentationStore` manages `UserDefaults` dismissal tracking, login-item suppression, and external-action suppression.
- **Localized chrome**: Built-in chrome in English, Simplified and Traditional Chinese, Japanese, Korean, German, French, and Spanish.

## Installation

Add OnboardKit using Swift Package Manager:

```swift
dependencies: [
    .package(url: "https://github.com/slippinstudio/OnboardKit.git", from: "1.0.0")
]
```

## Quick Start

Keep a strong reference to `OnboardWindowController` for the lifetime of the onboarding window:

```swift
import OnboardKit

@MainActor
final class OnboardingCoordinator {
    private let store = OnboardPresentationStore(dismissedKey: "onboarding.dismissed")
    private var windowController: OnboardWindowController?

    func presentIfNeeded() {
        store.prepareLaunch(isDefaultLaunch: true, isLoginItem: false)
        guard store.shouldPresentAutomatically else { return }

        let controller = OnboardWindowController(
            steps: [
                .welcome(OnboardWelcomeContent(
                    title: "Welcome to MyApp",
                    subtitle: "A fast, native Mac utility."
                )),
                .permissions(OnboardPermissionsContent(
                    title: "Permissions",
                    subtitle: "Enable access for automation features.",
                    items: [
                        OnboardPermissionItem(
                            id: "accessibility",
                            icon: .system("hand.raised.fill"),
                            title: "Accessibility",
                            description: "Required to control other app windows.",
                            isRequired: true,
                            status: .notGranted,
                            onRequest: {
                                // Trigger system prompt or GrantKit.CompanionPanelController.startGuidance(...)
                            }
                        )
                    ]
                )),
                .complete(OnboardCompleteContent(
                    title: "You're All Set",
                    subtitle: "MyApp is ready in your menu bar."
                ))
            ],
            configuration: OnboardConfiguration(
                introStyle: .orbit,
                celebrationStyle: .confetti,
                transitionStyle: .fade
            ),
            onCompleted: store.markDismissed,
            onDismissed: store.markDismissed
        )

        windowController = controller
        controller.present()
    }
}
```

> [!TIP]
> You can also embed `OnboardFlowView` directly inside your own SwiftUI sheet, window, or settings pane instead of using `OnboardWindowController`.

## Steps & Defaults

### Step Kinds

| Step | Purpose |
| --- | --- |
| `.welcome` | Hero app icon, optional badge, title, and subtitle. |
| `.highlights` | Feature list with icons and an optional footnote. |
| `.permissions` | Required/optional permission rows with status badges, reasons, and `onRefresh` hooks. |
| `.preferences` | Grouped toggles and pickers for first-run defaults. |
| `.tasks` | Host-managed setup tasks with statuses, progress, and optional actions. |
| `.custom` | Escape hatch for any host-owned SwiftUI view with optional `canContinue` gating. |
| `.complete` | Celebration checkmark badge, closing copy, and optional primary button title override. |

### Tasks and Navigation Locking

A `.tasks` step can continue once all required tasks reach `.completed`. Use `.running(progress: nil)` for an indeterminate bar or pass a fraction to show a bar and percentage. Finite values are clamped to `0...1`. Non-finite values display as indeterminate. The host runs tasks and updates their status.

```swift
let setup = OnboardStep.tasks(OnboardTasksContent(
    title: "Set up your workspace",
    items: [
        OnboardTaskItem(
            id: "workspace",
            icon: .system("folder"),
            title: "Prepare files",
            status: .running(progress: 0.4),
            isRequired: true
        )
    ]
))

// Use stable step and item IDs when updating the full flow.
controller.update(steps: [setup], isBusy: true)
```

Pass `isBusy` to the controller's `update` method or to an embedded `OnboardFlowView` to lock Back, Next, Finish, and Restart. The window rejects close requests while busy by default. Set `shouldClose` to customize this policy. `requestClose()` uses the same policy as the window's close button, and `closeWindow()` closes directly. Updates keep the current step by ID and reconcile preference controls to the host's latest values.

### Icons and Chrome Copy

Highlight, permission, and task rows accept `.system("name", tint: .blue)` for a custom tint, `.system("name")` for the row's default tint, or `.image(nsImage)` for original colors. Welcome and configuration app icons accept `NSImage`. Start with the locale's default chrome copy and override the strings you need.

```swift
var copy = OnboardChromeCopy.defaults(for: .fr)
copy.finish = "Ouvrir l’app"
let configuration = OnboardConfiguration(locale: .fr, chromeCopy: copy)
```

### `OnboardConfiguration` Defaults

| Property | Default |
| --- | --- |
| `windowSize` | `420 × 520` |
| `introStyle` | `.orbit` |
| `celebrationStyle` | `.confetti` |
| `transitionStyle` | `.fade` |
| `showsStepIndicator` | `true` |
| `locale` | `.system` |
| `simulateReduceMotion` | `false` |
| `animationSpeed` | `1.0` (clamped to `>= 0.25`; non-finite values fall back to `0.25`) |

## Pairing with GrantKit

Apps that need side-docked System Settings guidance can pair `OnboardKit` with [`GrantKit`](https://github.com/slippinstudio/GrantKit) without adding a library dependency:

1. Keep `OnboardWindowController` non-floating (the default) so System Settings and `GrantKit`'s side-docked companion panel are never obscured.
2. In a permission row's `onRequest`, invoke `companion.startGuidance(for: ...)` and call `controller.bringToFront()` in `onGranted`.
3. In `onDismissed`, call `companion.dismiss()` so closing onboarding early never leaves an orphan floating panel behind.

## Playground App

`Playground/OnboardKitPlayground.xcodeproj` is a standalone, zero-dependency, unsigned (`ad-hoc`) debug showcase referencing the root Swift Package directly (`..`). It lets you:

- Switch between flow presets (`All Steps`, `Standard`, `Light Guide`, `Single Card`) and toggle individual steps.
- Preview `.orbit`, `.liquidFocus`, `.shatter`, `.none`, `.fade`, `.slideFade`, `.confetti`, and `.pulse` (including animation speed and simulated Reduce Motion).
- Test mock permissions, simulated task progress, busy navigation, close interception, localized chrome, and both card sizes.

```bash
open Playground/OnboardKitPlayground.xcodeproj
```

Because `Playground/` is completely decoupled from `Package.swift`, removing that directory leaves a pure Swift package.
