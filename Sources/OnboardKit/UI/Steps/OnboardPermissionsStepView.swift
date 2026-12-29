import SwiftUI

struct OnboardPermissionsStepView: View {
    let content: OnboardPermissionsContent
    let copy: OnboardChromeCopy
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(content.items.enumerated()), id: \.element.id) { index, item in
                permissionRow(item)
                if index < content.items.count - 1 {
                    Divider()
                        .padding(.leading, 58)
                }
            }
        }
        .background(OnboardGroupedCardBackground())
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onAppear {
            content.onRefresh?()
        }
    }

    private func permissionRow(_ item: OnboardPermissionItem) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(statusColor(item.status).opacity(0.13))
                    .frame(width: 34, height: 34)
                Image(systemName: item.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(statusColor(item.status))
            }

            VStack(alignment: .leading, spacing: 3) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .lineLimit(1)

                        Text(item.isRequired ? copy.requiredBadge : copy.optionalBadge)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(item.isRequired ? Color.orange : Color.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(item.isRequired ? Color.orange.opacity(0.14) : Color.primary.opacity(0.07))
                            )
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(item.isRequired ? copy.requiredBadge : copy.optionalBadge)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(item.isRequired ? Color.orange : Color.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(item.isRequired ? Color.orange.opacity(0.14) : Color.primary.opacity(0.07))
                            )
                    }
                }

                Text(item.description)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let reason = statusReason(for: item.status) {
                    Text(reason)
                        .font(.system(size: 10.5))
                        .foregroundStyle(statusColor(item.status))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .help(reason)
                }
            }

            Spacer(minLength: 8)

            permissionTrailing(item)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .animation(
            reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.72),
            value: item.status
        )
    }

    @ViewBuilder
    private func permissionTrailing(_ item: OnboardPermissionItem) -> some View {
        switch item.status {
        case .granted:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text(copy.granted)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(Color(nsColor: .systemGreen))
            .transition(.scale(scale: 0.85).combined(with: .opacity))

        case .checking:
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.small)
                Text(copy.checking)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)

        case .requiresApproval:
            Button(action: item.onRequest) {
                Text(copy.pendingApproval)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .modifier(OnboardAdaptiveActionButton(prominent: false, tint: .orange))
            .accessibilityLabel("\(item.title), \(copy.pendingApproval)")

        case .denied:
            let actionTitle = item.actionTitle ?? copy.grant
            Button(action: item.onRequest) {
                Text(actionTitle)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .modifier(OnboardAdaptiveActionButton(prominent: false, tint: .red))
            .accessibilityLabel("\(item.title), \(actionTitle)")

        case .unavailable:
            Text(copy.unavailable)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

        case .notGranted:
            let actionTitle = item.actionTitle ?? copy.grant
            Button(action: item.onRequest) {
                Text(actionTitle)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .modifier(OnboardAdaptiveActionButton(prominent: true, tint: nil))
            .accessibilityLabel("\(item.title), \(actionTitle)")
        }
    }

    private func statusColor(_ status: OnboardPermissionStatus) -> Color {
        switch status {
        case .granted:
            return Color(nsColor: .systemGreen)
        case .requiresApproval:
            return Color(nsColor: .systemOrange)
        case .denied:
            return Color(nsColor: .systemRed)
        case .checking, .notGranted, .unavailable:
            return Color.accentColor
        }
    }

    private func statusReason(for status: OnboardPermissionStatus) -> String? {
        switch status {
        case .denied(let reason):
            if let reason, !reason.isEmpty {
                return reason
            }
            return copy.denied
        case .unavailable(let reason):
            guard let reason, !reason.isEmpty else { return nil }
            return reason
        case .granted, .checking, .requiresApproval, .notGranted:
            return nil
        }
    }
}

/// OS-adaptive inline action button: native Liquid Glass capsules on macOS 26+,
/// standard bordered controls on macOS 13–15.
private struct OnboardAdaptiveActionButton: ViewModifier {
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
