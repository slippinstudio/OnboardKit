import SwiftUI

struct OnboardPreferencesStepView: View {
    let stepID: String
    let content: OnboardPreferencesContent
    let preferenceOverrides: OnboardPreferenceOverrideStore?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(content.items.enumerated()), id: \.element.id) { index, item in
                preferenceRow(item)
                if index < content.items.count - 1 {
                    Divider()
                        .padding(.leading, 48)
                }
            }
        }
        .background(OnboardGroupedCardBackground())
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func preferenceRow(_ item: OnboardPreferenceItem) -> some View {
        let key = OnboardPreferenceOverrideKey(stepID: stepID, itemID: item.id)
        switch item {
        case .toggle(_, let systemImage, let title, let subtitle, let isOn, let onChange):
            if let preferenceOverrides {
                OnboardHostedPreferenceToggleRow(
                    store: preferenceOverrides,
                    key: key,
                    systemImage: systemImage,
                    title: title,
                    subtitle: subtitle,
                    value: isOn,
                    onChange: onChange
                )
            } else {
                OnboardPreferenceToggleRow(
                    systemImage: systemImage,
                    title: title,
                    subtitle: subtitle,
                    isOn: Binding(get: { isOn }, set: { onChange($0) })
                )
            }

        case .picker(_, let systemImage, let title, let subtitle, let options, let selection, let onChange):
            if let preferenceOverrides {
                OnboardHostedPreferencePickerRow(
                    store: preferenceOverrides,
                    key: key,
                    systemImage: systemImage,
                    title: title,
                    subtitle: subtitle,
                    options: options,
                    value: selection,
                    onChange: onChange
                )
            } else {
                OnboardPreferencePickerRow(
                    systemImage: systemImage,
                    title: title,
                    subtitle: subtitle,
                    options: options,
                    selection: Binding(get: { selection }, set: { onChange($0) })
                )
            }
        }
    }
}

private struct OnboardHostedPreferenceToggleRow: View {
    @ObservedObject var store: OnboardPreferenceOverrideStore
    let key: OnboardPreferenceOverrideKey
    let systemImage: String?
    let title: String
    let subtitle: String?
    let value: Bool
    let onChange: @MainActor (Bool) -> Void

    var body: some View {
        OnboardPreferenceToggleRow(
            systemImage: systemImage,
            title: title,
            subtitle: subtitle,
            isOn: Binding(
                get: { store.toggleOverrides[key] ?? value },
                set: { newValue in
                    store.toggleOverrides[key] = newValue
                    onChange(newValue)
                }
            )
        )
    }
}

private struct OnboardHostedPreferencePickerRow: View {
    @ObservedObject var store: OnboardPreferenceOverrideStore
    let key: OnboardPreferenceOverrideKey
    let systemImage: String?
    let title: String
    let subtitle: String?
    let options: [OnboardPickerOption]
    let value: String
    let onChange: @MainActor (String) -> Void

    var body: some View {
        OnboardPreferencePickerRow(
            systemImage: systemImage,
            title: title,
            subtitle: subtitle,
            options: options,
            selection: Binding(
                get: { store.pickerOverrides[key] ?? value },
                set: { newValue in
                    store.pickerOverrides[key] = newValue
                    onChange(newValue)
                }
            )
        )
    }
}

private struct OnboardPreferenceToggleRow: View {
    let systemImage: String?
    let title: String
    let subtitle: String?
    let isOn: Binding<Bool>

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 10)

            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct OnboardPreferencePickerRow: View {
    let systemImage: String?
    let title: String
    let subtitle: String?
    let options: [OnboardPickerOption]
    let selection: Binding<String>

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 10)

            Picker(title, selection: selection) {
                ForEach(options) { option in
                    Text(option.title).tag(option.id)
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
