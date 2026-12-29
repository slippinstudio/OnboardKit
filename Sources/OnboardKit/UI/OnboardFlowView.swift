import AppKit
import SwiftUI

private struct OnboardHeroIconFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}

/// Portrait onboarding flow with composable steps, circular arrow navigation,
/// subtle capsule progress indicator, and pluggable intro/transition/celebration animations.
public struct OnboardFlowView: View {
    public let steps: [OnboardStep]
    public let configuration: OnboardConfiguration
    @Binding public var currentStepIndex: Int
    public let replayIntroToken: UUID
    public let replayCelebrationToken: UUID
    public let showsCardChrome: Bool
    private let isHostedInWindow: Bool
    private let preferenceOverrides: OnboardPreferenceOverrideStore?
    public let onWindowChromeVisibilityChanged: (@MainActor (Bool) -> Void)?
    public let onStepChanged: (@MainActor (Int, OnboardStep) -> Void)?
    public let onRestart: (@MainActor () -> Void)?
    public let onCompleted: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var introFinished: Bool
    @State private var isSurfaceVisible: Bool
    @State private var chromeRevealProgress: Double
    @State private var heroIconFrame: CGRect?
    @State private var introCycleID: UUID
    @StateObject private var navigationDirection: OnboardNavigationDirection
    @Namespace private var footerNamespace

    public static let defaultReplayToken = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    public init(
        steps: [OnboardStep],
        configuration: OnboardConfiguration = OnboardConfiguration(),
        currentStepIndex: Binding<Int>,
        replayIntroToken: UUID = OnboardFlowView.defaultReplayToken,
        replayCelebrationToken: UUID = OnboardFlowView.defaultReplayToken,
        showsCardChrome: Bool = false,
        onWindowChromeVisibilityChanged: (@MainActor (Bool) -> Void)? = nil,
        onStepChanged: (@MainActor (Int, OnboardStep) -> Void)? = nil,
        onRestart: (@MainActor () -> Void)? = nil,
        onCompleted: @escaping @MainActor () -> Void
    ) {
        self.init(
            steps: steps,
            configuration: configuration,
            currentStepIndex: currentStepIndex,
            replayIntroToken: replayIntroToken,
            replayCelebrationToken: replayCelebrationToken,
            showsCardChrome: showsCardChrome,
            isHostedInWindow: false,
            preferenceOverrides: nil,
            skipInitialIntro: false,
            onWindowChromeVisibilityChanged: onWindowChromeVisibilityChanged,
            onStepChanged: onStepChanged,
            onRestart: onRestart,
            onCompleted: onCompleted
        )
    }

    init(
        steps: [OnboardStep],
        configuration: OnboardConfiguration = OnboardConfiguration(),
        currentStepIndex: Binding<Int>,
        replayIntroToken: UUID = OnboardFlowView.defaultReplayToken,
        replayCelebrationToken: UUID = OnboardFlowView.defaultReplayToken,
        showsCardChrome: Bool = false,
        isHostedInWindow: Bool,
        preferenceOverrides: OnboardPreferenceOverrideStore?,
        skipInitialIntro: Bool,
        onWindowChromeVisibilityChanged: (@MainActor (Bool) -> Void)? = nil,
        onStepChanged: (@MainActor (Int, OnboardStep) -> Void)? = nil,
        onRestart: (@MainActor () -> Void)? = nil,
        onCompleted: @escaping @MainActor () -> Void
    ) {
        self.steps = steps
        self.configuration = configuration
        self._currentStepIndex = currentStepIndex
        self.replayIntroToken = replayIntroToken
        self.replayCelebrationToken = replayCelebrationToken
        self.showsCardChrome = showsCardChrome
        self.isHostedInWindow = isHostedInWindow
        self.preferenceOverrides = preferenceOverrides
        self.onWindowChromeVisibilityChanged = onWindowChromeVisibilityChanged
        self.onStepChanged = onStepChanged
        self.onRestart = onRestart
        self.onCompleted = onCompleted
        let startsWithIntro = configuration.introStyle != .none && !skipInitialIntro
        let startsFrameless = startsWithIntro && !configuration.simulateReduceMotion
        self._introFinished = State(initialValue: !startsWithIntro)
        self._isSurfaceVisible = State(initialValue: !startsFrameless)
        self._chromeRevealProgress = State(initialValue: startsWithIntro ? 0 : 1)
        self._introCycleID = State(initialValue: replayIntroToken)
        let initialIndex = steps.isEmpty ? 0 : min(max(currentStepIndex.wrappedValue, 0), steps.count - 1)
        self._navigationDirection = StateObject(wrappedValue: OnboardNavigationDirection(initialIndex: initialIndex))
    }

    private var effectiveReduceMotion: Bool {
        systemReduceMotion || configuration.simulateReduceMotion
    }

    private var isInteractionReady: Bool {
        introFinished || configuration.introStyle == .none
    }

    private var copy: OnboardChromeCopy {
        configuration.resolvedCopy
    }

    private var appIcon: NSImage {
        configuration.resolvedAppIcon
    }

    private var introAppIcon: NSImage {
        if let currentStep, case .welcome(let content) = currentStep.kind, let customIcon = content.icon {
            return customIcon
        }
        if let first = steps.first, case .welcome(let content) = first.kind, let customIcon = content.icon {
            return customIcon
        }
        return appIcon
    }

    private var clampedIndex: Int {
        guard !steps.isEmpty else { return 0 }
        return min(max(currentStepIndex, 0), steps.count - 1)
    }

    private var currentStep: OnboardStep? {
        guard !steps.isEmpty else { return nil }
        return steps[clampedIndex]
    }

    private var isFirstStep: Bool {
        clampedIndex == 0
    }

    private var isLastStep: Bool {
        clampedIndex >= max(steps.count - 1, 0)
    }

    private var showsBackButton: Bool {
        guard let currentStep else { return false }
        return steps.count > 1 && !isFirstStep && !currentStep.isComplete
    }

    private var isSingleActionFooter: Bool {
        !showsBackButton
    }

    private var showsStepIndicator: Bool {
        configuration.showsStepIndicator && steps.count > 1
    }

    private var primaryButtonTitle: String {
        guard let currentStep else { return copy.finish }
        if let customTitle = currentStep.nextButtonTitle {
            return customTitle
        }
        if case .complete(let content) = currentStep.kind, let title = content.primaryButtonTitle {
            return title
        }
        if isLastStep || currentStep.isComplete {
            return copy.finish
        }
        if currentStep.isWelcome {
            return copy.start
        }
        return copy.next
    }

    private var stepTransition: AnyTransition {
        if effectiveReduceMotion || configuration.transitionStyle == .fade {
            return .opacity
        }
        let width = configuration.windowSize.width
        return .asymmetric(
            insertion: .modifier(
                active: OnboardSlideFadeModifier(isActive: true, isInsertion: true, width: width, direction: navigationDirection),
                identity: OnboardSlideFadeModifier(isActive: false, isInsertion: true, width: width, direction: navigationDirection)
            ),
            removal: .modifier(
                active: OnboardSlideFadeModifier(isActive: true, isInsertion: false, width: width, direction: navigationDirection),
                identity: OnboardSlideFadeModifier(isActive: false, isInsertion: false, width: width, direction: navigationDirection)
            )
        )
    }

    public var body: some View {
        let heroIconFrameBinding = $heroIconFrame
        let currentIndex = clampedIndex
        let _ = navigationDirection.sync(to: currentIndex)
        let introTrigger = OnboardIntroTrigger(
            token: replayIntroToken,
            style: configuration.introStyle,
            reduceMotion: effectiveReduceMotion
        )
        ZStack {
            // Rounded window card surface hidden during frameless intro.
            Group {
                if showsCardChrome {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                        .shadow(color: isHostedInWindow ? .clear : .black.opacity(0.16), radius: isHostedInWindow ? 0 : 28, y: isHostedInWindow ? 0 : 12)
                } else {
                    Color(nsColor: .windowBackgroundColor)
                }
            }
            .scaleEffect(isSurfaceVisible ? 1.0 : 0.86)
            .opacity(isSurfaceVisible ? 1.0 : 0.0)
            .allowsHitTesting(isSurfaceVisible)

            if let step = currentStep {
                stepShell(step: step)
                    .allowsHitTesting(isInteractionReady)
                    .disabled(!isInteractionReady)
            }

            if !introFinished && configuration.introStyle != .none {
                OnboardIntroOverlay(
                    style: configuration.introStyle,
                    appIcon: introAppIcon,
                    reduceMotion: effectiveReduceMotion,
                    animationSpeed: configuration.effectiveAnimationSpeed,
                    targetIconFrame: heroIconFrame,
                    onRevealSurface: {
                        revealSurface()
                    }
                ) {
                    let seamlessHandoff = configuration.introStyle != .shatter && heroIconFrame != nil && !effectiveReduceMotion
                    if seamlessHandoff {
                        // Atomic swap: intro icon sits directly over Welcome icon at opacity 1.
                        var tx = Transaction()
                        tx.disablesAnimations = true
                        withTransaction(tx) {
                            introFinished = true
                        }
                        revealSurface()
                        withAnimation(.easeOut(duration: 0.28 / configuration.effectiveAnimationSpeed)) {
                            chromeRevealProgress = 1.0
                        }
                    } else {
                        revealSurface()
                        withAnimation(.easeOut(duration: effectiveReduceMotion ? 0.15 : 0.36 / configuration.effectiveAnimationSpeed)) {
                            introFinished = true
                            chromeRevealProgress = 1.0
                        }
                    }
                }
                .id(introCycleID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .coordinateSpace(name: "OnboardFlowCanvas")
        .onPreferenceChange(OnboardHeroIconFrameKey.self) { frame in
            MainActor.assumeIsolated {
                heroIconFrameBinding.wrappedValue = frame
            }
        }
        .frame(width: configuration.windowSize.width, height: configuration.windowSize.height)
        .onAppear {
            let frameless = configuration.introStyle != .none && !effectiveReduceMotion && !introFinished
            if !frameless {
                isSurfaceVisible = true
            }
            onWindowChromeVisibilityChanged?(!frameless)
        }
        .onChange(of: introTrigger) { trigger in
            if trigger.style == .none {
                introFinished = true
                revealSurface()
                chromeRevealProgress = 1.0
                return
            }
            guard trigger.token != introCycleID else { return }
            let frameless = !trigger.reduceMotion
            onWindowChromeVisibilityChanged?(!frameless)
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                isSurfaceVisible = !frameless
                chromeRevealProgress = 0.0
                introCycleID = trigger.token
                introFinished = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if let step = currentStep, case .permissions(let permissions) = step.kind {
                permissions.onRefresh?()
            }
        }
    }

    private func revealSurface() {
        onWindowChromeVisibilityChanged?(true)
        if effectiveReduceMotion {
            isSurfaceVisible = true
            return
        }
        withAnimation(.spring(response: 0.34 / configuration.effectiveAnimationSpeed, dampingFraction: 0.82)) {
            isSurfaceVisible = true
        }
    }

    private var topTitleBar: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: 76, height: 36)

            if isHostedInWindow {
                OnboardWindowDragArea()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Spacer(minLength: 0)
            }

            if configuration.showsRestartButton {
                OnboardRestartButton(title: copy.restart, action: handleRestart)
                    .padding(.trailing, 14)
                    .opacity(chromeRevealProgress)
                    .allowsHitTesting(isInteractionReady)
                    .disabled(!isInteractionReady)
            }
        }
        .frame(height: 36)
    }

    private func stepShell(step: OnboardStep) -> some View {
        VStack(spacing: 0) {
            topTitleBar

            ZStack(alignment: .top) {
                if step.isWelcome || step.isComplete {
                    ScrollView(.vertical, showsIndicators: false) {
                        stepBody(step: step)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 20)
                            .padding(.horizontal, 44)
                            .padding(.bottom, 16)
                    }
                    .id("\(clampedIndex)-\(step.id)")
                    .transition(stepTransition)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if let header = stepHeaderInfo(for: step) {
                            stepHeader(title: header.title, subtitle: header.subtitle)
                                .padding(.horizontal, 32)
                                .padding(.bottom, 18)
                        }

                        ScrollView(.vertical, showsIndicators: false) {
                            stepBody(step: step)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 32)
                                .padding(.bottom, 12)
                        }
                    }
                    .id("\(clampedIndex)-\(step.id)")
                    .transition(stepTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()

            footerSection(step: step)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .opacity(chromeRevealProgress)
                .offset(y: (1 - chromeRevealProgress) * 10)
        }
        .opacity(step.isWelcome ? 1.0 : chromeRevealProgress)
        .animation(
            effectiveReduceMotion
                ? .easeOut(duration: 0.15)
                : .spring(response: 0.36 / configuration.effectiveAnimationSpeed, dampingFraction: 0.86),
            value: clampedIndex
        )
    }

    private func stepHeaderInfo(for step: OnboardStep) -> (title: String, subtitle: String)? {
        switch step.kind {
        case .highlights(let content):
            return (content.title, content.subtitle)
        case .permissions(let content):
            return (content.title, content.subtitle)
        case .preferences(let content):
            return (content.title, content.subtitle)
        case .custom(let content):
            if content.title != nil || content.subtitle != nil {
                return (content.title ?? "", content.subtitle ?? "")
            }
            return nil
        case .welcome, .complete:
            return nil
        }
    }

    @ViewBuilder
    private func stepBody(step: OnboardStep) -> some View {
        switch step.kind {
        case .welcome(let content):
            welcomeContentView(content)
        case .highlights(let content):
            highlightsContentView(content)
        case .permissions(let content):
            permissionsContentView(content)
        case .preferences(let content):
            preferencesContentView(stepID: step.id, content)
        case .complete(let content):
            completeContentView(content)
        case .custom(let content):
            customContentView(content)
        }
    }

    private func welcomeContentView(_ content: OnboardWelcomeContent) -> some View {
        let showWelcomeIcon = introFinished || configuration.introStyle == .none
        return VStack(alignment: .leading, spacing: 0) {
            Image(nsImage: content.icon ?? appIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: OnboardHeroIconFrameKey.self,
                            value: geo.frame(in: .named("OnboardFlowCanvas"))
                        )
                    }
                )
                .opacity(showWelcomeIcon ? 1 : 0)
                .transaction { $0.animation = nil }
                .padding(.bottom, 20)

            Group {
                if let badge = content.badge, !badge.isEmpty {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(Color.accentColor.opacity(0.12))
                        )
                        .padding(.bottom, 10)
                }

                Text(content.title)
                    .font(.system(size: 20, weight: .bold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6)

                Text(content.subtitle)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(chromeRevealProgress)
            .offset(y: (1 - chromeRevealProgress) * 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func highlightsContentView(_ content: OnboardHighlightsContent) -> some View {
        VStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(content.items) { item in
                    HStack(alignment: .center, spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(item.tint.opacity(0.14))
                                .frame(width: 38, height: 38)
                            Image(systemName: item.systemImage)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(item.tint)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 13.5, weight: .semibold))
                            Text(item.description)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4)
                }
            }

            if let footnote = content.footnote, !footnote.isEmpty {
                Text(footnote)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
        }
    }

    private func permissionsContentView(_ content: OnboardPermissionsContent) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(content.items.enumerated()), id: \.element.id) { index, item in
                permissionRow(item)
                if index < content.items.count - 1 {
                    Divider()
                        .padding(.leading, 58)
                }
            }
        }
        .background(groupedCardBackground)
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
            effectiveReduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.72),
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

    private func preferencesContentView(stepID: String, _ content: OnboardPreferencesContent) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(content.items.enumerated()), id: \.element.id) { index, item in
                preferenceRow(stepID: stepID, item)
                if index < content.items.count - 1 {
                    Divider()
                        .padding(.leading, 48)
                }
            }
        }
        .background(groupedCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func preferenceRow(stepID: String, _ item: OnboardPreferenceItem) -> some View {
        let key = "\(stepID)::\(item.id)"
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

    private func completeContentView(_ content: OnboardCompleteContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            OnboardCelebrationView(
                style: content.celebration ?? configuration.celebrationStyle,
                reduceMotion: effectiveReduceMotion,
                animationSpeed: configuration.effectiveAnimationSpeed,
                size: 64
            )
            .id(replayCelebrationToken)
            .padding(.bottom, 20)

            Text(content.title)
                .font(.system(size: 20, weight: .bold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)

            Text(content.subtitle)
                .font(.system(size: 14.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func customContentView(_ content: OnboardCustomContent) -> some View {
        content.content()
    }

    private func stepHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !title.isEmpty {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stepIndicatorDots: some View {
        HStack(spacing: 5) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, _ in
                Capsule()
                    .fill(index == clampedIndex ? Color.primary : Color.primary.opacity(0.18))
                    .frame(width: index == clampedIndex ? 16 : 5, height: 5)
                    .animation(
                        effectiveReduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.78),
                        value: clampedIndex
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(copy.stepCounter(current: clampedIndex + 1, total: steps.count))
    }

    private func footerSection(step: OnboardStep) -> some View {
        Group {
            if isSingleActionFooter {
                VStack(spacing: 16) {
                    if showsStepIndicator {
                        stepIndicatorDots
                            .matchedGeometryEffect(id: "stepDots", in: footerNamespace)
                    }

                    Button(action: advance) {
                        Text(primaryButtonTitle)
                            .padding(.horizontal, 6)
                    }
                    .modifier(OnboardFooterCapsuleButton(prominent: true))
                    .disabled(!step.canContinue || !isInteractionReady)
                    .keyboardShortcut(.return, modifiers: [])
                    .matchedGeometryEffect(id: "primaryAction", in: footerNamespace)
                }
                .frame(maxWidth: .infinity)
            } else {
                HStack(spacing: 8) {
                    Button(copy.back, action: goBack)
                        .modifier(OnboardFooterCapsuleButton(prominent: false))
                        .disabled(!isInteractionReady)
                        .transition(effectiveReduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))

                    Spacer(minLength: 4)

                    if showsStepIndicator {
                        stepIndicatorDots
                            .matchedGeometryEffect(id: "stepDots", in: footerNamespace)
                    }

                    Spacer(minLength: 4)

                    Button(primaryButtonTitle, action: advance)
                        .modifier(OnboardFooterCapsuleButton(prominent: true))
                        .disabled(!step.canContinue || !isInteractionReady)
                        .keyboardShortcut(.return, modifiers: [])
                        .matchedGeometryEffect(id: "primaryAction", in: footerNamespace)
                }
            }
        }
        .animation(
            effectiveReduceMotion
                ? .easeOut(duration: 0.15)
                : .spring(response: 0.38 / configuration.effectiveAnimationSpeed, dampingFraction: 0.84),
            value: isSingleActionFooter
        )
    }

    private var groupedCardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.primary.opacity(0.035))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            )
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

    private func advance() {
        guard isInteractionReady, let currentStep, currentStep.canContinue else { return }
        if isLastStep || currentStep.isComplete {
            onCompleted()
            return
        }
        navigationDirection.isForward = true
        let nextIndex = min(clampedIndex + 1, steps.count - 1)
        currentStepIndex = nextIndex
        onStepChanged?(nextIndex, steps[nextIndex])
    }

    private func goBack() {
        guard isInteractionReady, clampedIndex > 0 else { return }
        navigationDirection.isForward = false
        let previousIndex = clampedIndex - 1
        currentStepIndex = previousIndex
        onStepChanged?(previousIndex, steps[previousIndex])
    }

    private func handleRestart() {
        guard isInteractionReady else { return }
        if let onRestart {
            onRestart()
            return
        }
        navigationDirection.isForward = false
        let previousIndex = clampedIndex
        currentStepIndex = 0
        if !steps.isEmpty, previousIndex != 0 {
            onStepChanged?(0, steps[0])
        }
        if configuration.introStyle == .none {
            introFinished = true
            revealSurface()
            chromeRevealProgress = 1.0
            return
        }
        let frameless = !effectiveReduceMotion
        if frameless {
            isSurfaceVisible = false
            onWindowChromeVisibilityChanged?(false)
        } else {
            isSurfaceVisible = true
            onWindowChromeVisibilityChanged?(true)
        }
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            chromeRevealProgress = 0.0
            introCycleID = UUID()
            introFinished = false
        }
    }
}

private struct OnboardRestartButton: View {
    let title: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(isHovered ? Color.primary.opacity(0.85) : Color.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(isHovered ? Color.primary.opacity(0.06) : Color.clear)
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isHovered ? Color.primary.opacity(0.38) : Color.primary.opacity(0.22),
                        style: StrokeStyle(lineWidth: 1, dash: [3, 2.5])
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(title)
    }
}

private struct OnboardWindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> OnboardDragNSView {
        OnboardDragNSView()
    }

    func updateNSView(_ nsView: OnboardDragNSView, context: Context) {}

    final class OnboardDragNSView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

private struct OnboardIntroTrigger: Equatable {
    let token: UUID
    let style: OnboardIntroStyle
    let reduceMotion: Bool
}

@MainActor
private final class OnboardNavigationDirection: ObservableObject {
    var isForward = true
    var lastIndex: Int

    init(initialIndex: Int) {
        self.lastIndex = initialIndex
    }

    func sync(to index: Int) {
        guard index != lastIndex else { return }
        isForward = index > lastIndex
        lastIndex = index
    }
}

private struct OnboardSlideFadeModifier: ViewModifier {
    let isActive: Bool
    let isInsertion: Bool
    let width: CGFloat
    let direction: OnboardNavigationDirection

    func body(content: Content) -> some View {
        let sign: CGFloat = isInsertion ? (direction.isForward ? 1 : -1) : (direction.isForward ? -1 : 1)
        content
            .offset(x: isActive ? sign * width : 0)
            .opacity(isActive ? 0 : 1)
    }
}

private struct OnboardHostedPreferenceToggleRow: View {
    @ObservedObject var store: OnboardPreferenceOverrideStore
    let key: String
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
    let key: String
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

/// OS-adaptive bottom-corner capsule navigation button matching native macOS onboarding dialogs.
private struct OnboardFooterCapsuleButton: ViewModifier {
    let prominent: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if prominent {
                content
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.regular)
            } else {
                content
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.regular)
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
                .controlSize(.regular)
        } else {
            content
                .buttonStyle(.bordered)
                .controlSize(.regular)
        }
    }
}
