import AppKit
import Foundation
import Testing
@testable import OnboardKit

extension OnboardKitTests {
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
}
