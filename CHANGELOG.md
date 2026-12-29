# Changelog

All notable changes to OnboardKit will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
