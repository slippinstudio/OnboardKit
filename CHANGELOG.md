# Changelog

All notable changes to OnboardKit will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.3] - 2026-12-29

### Changed
- Split `OnboardIntroView.swift` into per-engine files under `Sources/OnboardKit/Animations/Intro/` (`OnboardIntroOverlay`, `OnboardIntroHostHelpers`, `OnboardShatterIntroView`, `OnboardLiquidFocusIntroView`, `OnboardOrbitIntroView`).
- Extracted `OnboardPermissionsStepView` and `OnboardPreferencesStepView` under `Sources/OnboardKit/UI/Steps/` while keeping navigation chrome and intro handoff cohesive in `OnboardFlowView`.
- Split `OnboardKitTests.swift` by domain into `OnboardKitTests+Window`, `OnboardKitTests+Animations`, and `OnboardKitTests+Presentation`.

## [1.0.2] - 2026-12-29

### Added
- Added `.system` plus 8 built-in languages (`en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `de`, `fr`, `es`) via `OnboardLanguage` and expanded `OnboardLocale` resolution (including regional variants and script handling).
- Expanded `OnboardChromeCopy.resolved(for:override:)` defaults across all 14 chrome fields in all 8 languages.
- Localized `OnboardKitPlayground` presets, step content, animation lab options, logs, and status bar across all 8 languages, aligning `Settings` and `Open at Login` copy with official macOS 13+ terminology and updating `knownRegions`.

### Changed
- Removed legacy 2-language APIs (`OnboardLocale.isSimplifiedChinese` and `OnboardStrings.text(locale:zh:en:)`).
- Updated `OnboardFlowView` permission rows to use `ViewThatFits` with single-line badge/button sizing so long `de`/`fr`/`es` titles no longer truncate or wrap awkwardly in 420pt cards.

## [1.0.1] - 2026-12-29

### Fixed
- Fixed window click-through on the transparent rounded card surface and enabled native window dragging via an independent non-overlapping title bar and background dragging.

### Added
- Added optional `showsRestartButton` configuration, localized `OnboardChromeCopy.restart` copy, `OnboardFlowView.onRestart`, and `OnboardWindowController.restart()` with a dashed top-right capsule button to restart onboarding from step 1 and replay the intro animation.

## [1.0.0] - 2026-12-29

### Added
- Composable macOS 13+ onboarding flow (`OnboardFlowView` and `OnboardWindowController`) with `.welcome`, `.highlights`, `.permissions`, `.preferences`, `.custom`, and `.complete` steps.
- Modular intro animations (`.orbit`, `.liquidFocus`, `.shatter`, `.none`), step transitions (`.fade`, `.slideFade`), and completion celebrations (`.confetti`, `.pulse`, `.none`) with automatic Reduce Motion support.
- Launch gating and persistence via `OnboardPresentationStore` (dismissal tracking, login-item suppression, and external-action suppression).
- Built-in Simplified Chinese and English chrome copy with `OnboardChromeCopy` override for host apps supporting additional languages.
- OS-adaptive controls rendering native Liquid Glass capsules on macOS 26+ with standard bordered controls on macOS 13–15, guarded for Xcode 16.0–27 compatibility.
- Standalone, zero-dependency `Playground/OnboardKitPlayground.xcodeproj` showcase app for previewing presets, steps, animations, appearances, and card sizes.
