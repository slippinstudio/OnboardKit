import SwiftUI

struct OnboardTasksStepView: View {
    let content: OnboardTasksContent
    let copy: OnboardChromeCopy

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(content.items.enumerated()), id: \.element.id) { index, item in
                taskRow(item)
                if index < content.items.count - 1 {
                    Divider().padding(.leading, 58)
                }
            }
        }
        .background(OnboardGroupedCardBackground())
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func taskRow(_ item: OnboardTaskItem) -> some View {
        let color = statusColor(item.status)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                OnboardRowIcon(icon: item.icon, defaultTint: color, size: 34, symbolSize: 15, cornerRadius: 8)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold))

                    if let detail = item.detail, !detail.isEmpty {
                        Text(detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            statusLabels(item, color: color)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            statusLabels(item, color: color)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if item.primaryAction != nil || item.secondaryAction != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        actions(for: item)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        actions(for: item)
                    }
                }
                .padding(.leading, 44)
            }

            if case .running = item.status {
                progress(for: item)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func statusLabels(_ item: OnboardTaskItem, color: Color) -> some View {
        Text(statusTitle(item.status))
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(item.status == .completed || item.status == .failed ? color : .secondary)

        if item.isRequired {
            Text(copy.requiredBadge)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(Color.orange)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(Color.orange.opacity(0.14), in: Capsule())
        }
    }

    @ViewBuilder
    private func actions(for item: OnboardTaskItem) -> some View {
        if let action = item.primaryAction {
            actionButton(action, taskTitle: item.title, prominent: true)
        }
        if let action = item.secondaryAction {
            actionButton(action, taskTitle: item.title, prominent: false)
        }
    }

    private func actionButton(_ action: OnboardTaskAction, taskTitle: String, prominent: Bool) -> some View {
        Button(action: action.perform) {
            Text(action.title)
                .fixedSize(horizontal: false, vertical: true)
        }
        .modifier(OnboardAdaptiveActionButton(prominent: prominent, tint: nil))
        .disabled(!action.isEnabled)
        .accessibilityLabel("\(action.title), \(taskTitle)")
    }

    private func progress(for item: OnboardTaskItem) -> some View {
        let value = item.status.clampedProgress
        return VStack(alignment: .trailing, spacing: 3) {
            if let value {
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            // Keep the native progress value available on focus without posting announcements.
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(item.title)
        }
    }

    private func statusTitle(_ status: OnboardTaskStatus) -> String {
        switch status {
        case .pending: copy.taskPending
        case .checking: copy.checking
        case .running: copy.taskRunning
        case .completed: copy.taskCompleted
        case .failed: copy.taskFailed
        }
    }

    private func statusColor(_ status: OnboardTaskStatus) -> Color {
        switch status {
        case .pending: .secondary
        case .checking, .running: .accentColor
        case .completed: Color(nsColor: .systemGreen)
        case .failed: Color(nsColor: .systemRed)
        }
    }
}
