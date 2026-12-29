import AppKit
import SwiftUI

/// Smooth depth-of-field pull-focus intro: the icon emerges from soft optical bokeh
/// into razor-sharp focus, sweeps with a diagonal glass highlight, then glides to the hero icon slot.
public struct OnboardLiquidFocusIntroView: View {
    public let appIcon: NSImage
    public let reduceMotion: Bool
    public let animationSpeed: Double
    public let targetIconFrame: CGRect?
    public let onRevealSurface: (@MainActor () -> Void)?
    public let onComplete: @MainActor () -> Void

    private let baseIconSize: CGFloat = 124
    @State private var scale: CGFloat = 1.55
    @State private var blurRadius: CGFloat = 26
    @State private var opacity: Double = 0
    @State private var glowScale: CGFloat = 1.7
    @State private var glowOpacity: Double = 0
    @State private var sheenOffset: CGFloat = -160
    @State private var sheenOpacity: Double = 0
    @State private var offsetX: CGFloat = 0
    @State private var offsetY: CGFloat = 0
    @State private var latestTargetIconFrame: CGRect?
    @State private var latestCanvasSize: CGSize = .zero

    public init(
        appIcon: NSImage,
        reduceMotion: Bool,
        animationSpeed: Double = 1.0,
        targetIconFrame: CGRect? = nil,
        onRevealSurface: (@MainActor () -> Void)? = nil,
        onComplete: @escaping @MainActor () -> Void
    ) {
        self.appIcon = appIcon
        self.reduceMotion = reduceMotion
        self.animationSpeed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
        self.targetIconFrame = targetIconFrame
        self.onRevealSurface = onRevealSurface
        self.onComplete = onComplete
        self._latestTargetIconFrame = State(initialValue: targetIconFrame)
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.accentColor.opacity(0.32), Color.purple.opacity(0.14), Color.clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 130
                        )
                    )
                    .frame(width: 260, height: 260)
                    .scaleEffect(glowScale)
                    .opacity(glowOpacity)

                Image(nsImage: appIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: baseIconSize, height: baseIconSize)
                    .overlay(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.52), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 80, height: 200)
                        .rotationEffect(.degrees(24))
                        .offset(x: sheenOffset)
                        .opacity(sheenOpacity)
                        .mask(
                            Image(nsImage: appIcon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: baseIconSize, height: baseIconSize)
                        )
                    )
                    .scaleEffect(scale)
                    .blur(radius: blurRadius)
                    .opacity(opacity)
                    .offset(x: offsetX, y: offsetY)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                latestTargetIconFrame = targetIconFrame
                latestCanvasSize = geo.size
            }
            .onChange(of: targetIconFrame) { newFrame in
                latestTargetIconFrame = newFrame
            }
            .onChange(of: geo.size) { newSize in
                latestCanvasSize = newSize
            }
            .task {
                let speed = OnboardConfiguration.clampedAnimationSpeed(animationSpeed)
                if reduceMotion {
                    onRevealSurface?()
                    withAnimation(.easeOut(duration: 0.15)) {
                        scale = 1
                        blurRadius = 0
                        opacity = 1
                    }
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    onComplete()
                    return
                }

                withAnimation(.spring(response: 0.54 / speed, dampingFraction: 0.78)) {
                    scale = 1.0
                    blurRadius = 0
                    opacity = 1
                }
                withAnimation(.easeOut(duration: 0.56 / speed)) {
                    glowScale = 1.08
                    glowOpacity = 1
                }

                try? await Task.sleep(for: .milliseconds(Int((320.0 / speed).rounded())))
                guard !Task.isCancelled else { return }

                sheenOpacity = 1
                withAnimation(.easeInOut(duration: 0.34 / speed)) {
                    sheenOffset = 160
                }

                try? await Task.sleep(for: .milliseconds(Int((340.0 / speed).rounded())))
                guard !Task.isCancelled else { return }

                onRevealSurface?()
                let canvasSize = latestCanvasSize == .zero ? geo.size : latestCanvasSize
                if let target = latestTargetIconFrame {
                    let dx = target.midX - canvasSize.width / 2
                    let dy = target.midY - canvasSize.height / 2
                    let targetScale = target.width / baseIconSize
                    withAnimation(.easeInOut(duration: 0.32 / speed)) {
                        glowOpacity = 0
                        sheenOpacity = 0
                        offsetX = dx
                        offsetY = dy
                        scale = targetScale
                    }
                } else {
                    withAnimation(.easeInOut(duration: 0.32 / speed)) {
                        opacity = 0
                        glowOpacity = 0
                        sheenOpacity = 0
                        offsetY = -42
                        scale = 0.72
                    }
                }

                try? await Task.sleep(for: .milliseconds(Int((340.0 / speed).rounded())))
                guard !Task.isCancelled else { return }
                onComplete()
            }
        }
    }
}
