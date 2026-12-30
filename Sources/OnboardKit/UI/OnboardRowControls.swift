import SwiftUI

struct OnboardRowIcon: View {
    let icon: OnboardIcon
    let defaultTint: Color
    let size: CGFloat
    let symbolSize: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            switch icon {
            case .system(let name, let tint):
                let color = tint ?? defaultTint
                Image(systemName: name)
                    .font(.system(size: symbolSize, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: size, height: size)
                    .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: cornerRadius))
            case .image(let image):
                Image(nsImage: image)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// OS-adaptive inline action button: native Liquid Glass capsules on macOS 26+,
/// standard bordered controls on macOS 13–15.
struct OnboardAdaptiveActionButton: ViewModifier {
    let prominent: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if prominent {
                content
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(tint)
            } else {
                content
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(tint)
            }
        } else {
            legacyButton(content)
        }
        #else
        legacyButton(content)
        #endif
    }

    @ViewBuilder
    private func legacyButton(_ content: Content) -> some View {
        if prominent {
            content
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(tint)
        } else {
            content
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(tint)
        }
    }
}
