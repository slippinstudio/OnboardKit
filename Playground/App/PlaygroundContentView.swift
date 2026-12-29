import AppKit
import OnboardKit
import SwiftUI

private enum FlowPreset: String, CaseIterable, Identifiable {
    case allSteps
    case standard
    case lightweight
    case minimal

    var id: String { rawValue }

    func title(locale: OnboardLocale) -> String {
        switch self {
        case .allSteps: return OnboardStrings.text(locale: locale, zh: "全功能 (6 步)", en: "All Steps (6)")
        case .standard: return OnboardStrings.text(locale: locale, zh: "标准向导 (4 步)", en: "Standard (4)")
        case .lightweight: return OnboardStrings.text(locale: locale, zh: "轻量引导 (2 步)", en: "Light Guide (2)")
        case .minimal: return OnboardStrings.text(locale: locale, zh: "极简单页 (1 步)", en: "Single Card (1)")
        }
    }
}

private enum CardSizePreset: String, CaseIterable, Identifiable {
    case compact
    case spacious

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .compact: return CGSize(width: 420, height: 520)
        case .spacious: return CGSize(width: 460, height: 560)
        }
    }

    var label: String {
        switch self {
        case .compact: return "420 × 520"
        case .spacious: return "460 × 560"
        }
    }
}

private enum MockPermissionKind: Hashable {
    case fullDiskAccess
    case accessibility
}

private enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    func title(locale: OnboardLocale) -> String {
        switch self {
        case .system: return OnboardStrings.text(locale: locale, zh: "跟随系统", en: "System")
        case .light: return OnboardStrings.text(locale: locale, zh: "浅色", en: "Light")
        case .dark: return OnboardStrings.text(locale: locale, zh: "深色", en: "Dark")
        }
    }
}

@MainActor
private func makeDemoAppIcon() -> NSImage {
    let size = NSSize(width: 512, height: 512)
    let image = NSImage(size: size)
    image.lockFocus()

    let outerRect = NSRect(x: 36, y: 36, width: 440, height: 440)
    let cornerRadius: CGFloat = 104
    let path = NSBezierPath(roundedRect: outerRect, xRadius: cornerRadius, yRadius: cornerRadius)

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.62, blue: 1.00, alpha: 1.0),
        NSColor(calibratedRed: 0.31, green: 0.36, blue: 0.96, alpha: 1.0),
        NSColor(calibratedRed: 0.56, green: 0.24, blue: 0.90, alpha: 1.0)
    ])
    gradient?.draw(in: path, angle: -45)

    // Subtle top sheen
    let sheenPath = NSBezierPath(roundedRect: outerRect, xRadius: cornerRadius, yRadius: cornerRadius)
    let sheen = NSGradient(colors: [
        NSColor.white.withAlphaComponent(0.30),
        NSColor.white.withAlphaComponent(0.0)
    ])
    sheen?.draw(in: sheenPath, angle: -90)

    // Subtle inner rim
    NSColor.white.withAlphaComponent(0.24).setStroke()
    path.lineWidth = 4
    path.stroke()

    if let symbol = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 210, weight: .semibold))
    {
        let tinted = NSImage(size: symbol.size)
        tinted.lockFocus()
        symbol.draw(in: NSRect(origin: .zero, size: symbol.size))
        NSColor.white.set()
        NSRect(origin: .zero, size: symbol.size).fill(using: .sourceAtop)
        tinted.unlockFocus()

        let drawRect = NSRect(
            x: (size.width - symbol.size.width) / 2,
            y: (size.height - symbol.size.height) / 2,
            width: symbol.size.width,
            height: symbol.size.height
        )
        tinted.draw(in: drawRect)
    }

    image.unlockFocus()
    return image
}

@MainActor
private final class PlaygroundState: ObservableObject {
    @Published var activePreset: FlowPreset = .allSteps
    @Published var includeWelcome = true
    @Published var includeHighlights = true
    @Published var includePermissions = true
    @Published var includePreferences = true
    @Published var includeCustom = true
    @Published var includeComplete = true

    @Published var introStyle: OnboardIntroStyle = .orbit
    @Published var celebrationStyle: OnboardCelebrationStyle = .confetti
    @Published var transitionStyle: OnboardTransitionStyle = .fade
    @Published var animationSpeed: Double = 1.0
    @Published var cardSizePreset: CardSizePreset = .compact
    @Published var showsStepIndicator = true
    @Published var simulateReduceMotion = false
    @Published var allowsContinueWithoutRequired = true

    @Published var locale: OnboardLocale = .zhHans
    @Published var appearance: AppearanceMode = .system

    @Published var currentStepIndex = 0
    @Published var replayIntroToken = UUID()
    @Published var replayCelebrationToken = UUID()

    // Mock permission statuses
    @Published var mockFDAStatus: OnboardPermissionStatus = .notGranted
    @Published var mockAXStatus: OnboardPermissionStatus = .notGranted

    // Sample preferences
    @Published var launchAtLogin = true
    @Published var autoPaste = true
    @Published var updateChannel = "weekly"
    @Published var customInstalled = false

    @Published var statusLog: String = ""

    let demoIcon: NSImage = makeDemoAppIcon()
    private var windowController: OnboardWindowController?
    private var mockPermissionTasks: [MockPermissionKind: Task<Void, Never>] = [:]

    func applyPreset(_ preset: FlowPreset) {
        activePreset = preset
        switch preset {
        case .allSteps:
            includeWelcome = true
            includeHighlights = true
            includePermissions = true
            includePreferences = true
            includeCustom = true
            includeComplete = true
            introStyle = .orbit
            celebrationStyle = .confetti
            transitionStyle = .fade
            allowsContinueWithoutRequired = true
        case .standard:
            includeWelcome = true
            includeHighlights = false
            includePermissions = true
            includePreferences = true
            includeCustom = false
            includeComplete = true
            introStyle = .orbit
            celebrationStyle = .confetti
            transitionStyle = .slideFade
            allowsContinueWithoutRequired = false
        case .lightweight:
            includeWelcome = false
            includeHighlights = true
            includePermissions = false
            includePreferences = true
            includeCustom = false
            includeComplete = false
            introStyle = .liquidFocus
            celebrationStyle = .pulse
            transitionStyle = .slideFade
            allowsContinueWithoutRequired = true
        case .minimal:
            includeWelcome = true
            includeHighlights = false
            includePermissions = false
            includePreferences = false
            includeCustom = false
            includeComplete = false
            introStyle = .none
            celebrationStyle = .none
            transitionStyle = .fade
            allowsContinueWithoutRequired = true
        }
        currentStepIndex = 0
        replayIntroToken = UUID()
        syncStandaloneWindow()
    }

    func makeConfiguration() -> OnboardConfiguration {
        OnboardConfiguration(
            appIcon: demoIcon,
            windowSize: cardSizePreset.size,
            introStyle: introStyle,
            celebrationStyle: celebrationStyle,
            transitionStyle: transitionStyle,
            showsStepIndicator: showsStepIndicator,
            locale: locale,
            simulateReduceMotion: simulateReduceMotion,
            animationSpeed: animationSpeed
        )
    }

    func makeSteps() -> [OnboardStep] {
        var result: [OnboardStep] = []

        if includeWelcome {
            result.append(.welcome(OnboardWelcomeContent(
                title: OnboardStrings.text(locale: locale, zh: "欢迎使用 OnboardKit", en: "Welcome to OnboardKit"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "按需拼装你的 macOS 引导流程，统一视觉与动效。",
                    en: "Compose native macOS onboarding flows with unified style and motion."
                ),
                badge: activePreset.title(locale: locale)
            )))
        }

        if includeHighlights {
            result.append(.highlights(OnboardHighlightsContent(
                title: OnboardStrings.text(locale: locale, zh: "核心能力", en: "Highlights"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "一个库覆盖 macOS 应用常见的首次上手需求。",
                    en: "One lightweight package tailored for macOS utilities."
                ),
                items: [
                    OnboardHighlightItem(
                        id: "composable",
                        systemImage: "square.grid.2x2.fill",
                        tint: .blue,
                        title: OnboardStrings.text(locale: locale, zh: "按需组合步骤", en: "Composable Steps"),
                        description: OnboardStrings.text(
                            locale: locale,
                            zh: "1 步极简卡片或 6 步完整向导，自由增减与排序。",
                            en: "Use a single welcome card or a full multi-step wizard."
                        )
                    ),
                    OnboardHighlightItem(
                        id: "motion",
                        systemImage: "sparkles",
                        tint: .purple,
                        title: OnboardStrings.text(locale: locale, zh: "可插拔动效", en: "Modular Motion"),
                        description: OnboardStrings.text(
                            locale: locale,
                            zh: "Orbit、Liquid Focus、Shatter、Confetti、Pulse 或无动画。",
                            en: "Orbit, Liquid Focus, Shatter, Confetti, Pulse, or zero-delay None."
                        )
                    ),
                    OnboardHighlightItem(
                        id: "grantkit",
                        systemImage: "lock.shield.fill",
                        tint: .green,
                        title: OnboardStrings.text(locale: locale, zh: "与 GrantKit 配合", en: "GrantKit Ready"),
                        description: OnboardStrings.text(
                            locale: locale,
                            zh: "不强绑定依赖，授权时无缝唤起侧边伴随引导。",
                            en: "Decoupled design that pairs smoothly with side-docked guidance."
                        )
                    )
                ],
                footnote: OnboardStrings.text(
                    locale: locale,
                    zh: "所有动效都会自动尊重系统「减弱动态效果」设置。",
                    en: "All animations respect macOS Reduce Motion automatically."
                )
            )))
        }

        if includePermissions {
            result.append(.permissions(OnboardPermissionsContent(
                title: OnboardStrings.text(locale: locale, zh: "系统权限", en: "Permissions"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "当前为纯预览 Mock 模式，点击按钮体验状态与动效变化。",
                    en: "Mock preview mode. Click Grant to preview state transitions."
                ),
                items: [
                    OnboardPermissionItem(
                        id: "fda",
                        systemImage: "internaldrive.fill",
                        title: OnboardStrings.text(locale: locale, zh: "完全磁盘访问权限", en: "Full Disk Access"),
                        description: OnboardStrings.text(
                            locale: locale,
                            zh: "用于读取受保护的本地数据目录。",
                            en: "Used to read protected local data directories."
                        ),
                        isRequired: !allowsContinueWithoutRequired,
                        status: mockFDAStatus,
                        onRequest: { [weak self] in
                            self?.requestMockPermission(.fullDiskAccess)
                        }
                    ),
                    OnboardPermissionItem(
                        id: "ax",
                        systemImage: "hand.raised.fill",
                        title: OnboardStrings.text(locale: locale, zh: "辅助功能", en: "Accessibility"),
                        description: OnboardStrings.text(
                            locale: locale,
                            zh: "用于控制窗口、自动粘贴或触发快捷动作。",
                            en: "Used to manage windows, auto-paste, or run actions."
                        ),
                        isRequired: false,
                        status: mockAXStatus,
                        onRequest: { [weak self] in
                            self?.requestMockPermission(.accessibility)
                        }
                    )
                ],
                allowsContinueWithoutRequired: allowsContinueWithoutRequired
            )))
        }

        if includePreferences {
            result.append(.preferences(OnboardPreferencesContent(
                title: OnboardStrings.text(locale: locale, zh: "偏好设置", en: "Preferences"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "调整常用默认选项，之后随时可在设置中修改。",
                    en: "Choose your defaults. You can change these anytime in Settings."
                ),
                items: [
                    .toggle(
                        id: "login",
                        systemImage: "power.circle",
                        title: OnboardStrings.text(locale: locale, zh: "登录时自动启动", en: "Launch at Login"),
                        subtitle: OnboardStrings.text(
                            locale: locale,
                            zh: "在菜单栏静默待命，随时可用。",
                            en: "Keep ready in your menu bar."
                        ),
                        isOn: launchAtLogin,
                        onChange: { [weak self] value in
                            self?.launchAtLogin = value
                            self?.syncStandaloneWindow()
                        }
                    ),
                    .toggle(
                        id: "autopaste",
                        systemImage: "doc.on.clipboard",
                        title: OnboardStrings.text(locale: locale, zh: "自动填充结果", en: "Auto-Paste Result"),
                        subtitle: nil,
                        isOn: autoPaste,
                        onChange: { [weak self] value in
                            self?.autoPaste = value
                            self?.syncStandaloneWindow()
                        }
                    ),
                    .picker(
                        id: "updates",
                        systemImage: "arrow.triangle.2.circlepath",
                        title: OnboardStrings.text(locale: locale, zh: "检查更新频率", en: "Update Check"),
                        subtitle: nil,
                        options: [
                            OnboardPickerOption(
                                id: "daily",
                                title: OnboardStrings.text(locale: locale, zh: "每天", en: "Daily")
                            ),
                            OnboardPickerOption(
                                id: "weekly",
                                title: OnboardStrings.text(locale: locale, zh: "每周", en: "Weekly")
                            ),
                            OnboardPickerOption(
                                id: "manual",
                                title: OnboardStrings.text(locale: locale, zh: "仅手动", en: "Manual")
                            )
                        ],
                        selection: updateChannel,
                        onChange: { [weak self] value in
                            self?.updateChannel = value
                            self?.syncStandaloneWindow()
                        }
                    )
                ]
            )))
        }

        if includeCustom {
            result.append(.custom(
                id: "custom-slot",
                OnboardCustomContent(
                    title: OnboardStrings.text(locale: locale, zh: "自定义插槽", en: "Custom Slot"),
                    subtitle: OnboardStrings.text(
                        locale: locale,
                        zh: "适合环境检测、依赖安装或其他宿主专属步骤。",
                        en: "Ideal for environment checks, setup tasks, or any custom step."
                    ),
                    canContinue: true
                ) {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: self.customInstalled ? "checkmark.seal.fill" : "shippingbox.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(self.customInstalled ? Color.green : Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(OnboardStrings.text(
                                    locale: self.locale,
                                    zh: self.customInstalled ? "组件已就绪" : "运行环境检查",
                                    en: self.customInstalled ? "Components Ready" : "Environment Check"
                                ))
                                .font(.system(size: 13.5, weight: .semibold))
                                Text(OnboardStrings.text(
                                    locale: self.locale,
                                    zh: "这里可以嵌入任意宿主 SwiftUI 视图。",
                                    en: "Embed any host-owned SwiftUI view here."
                                ))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(OnboardStrings.text(
                                locale: self.locale,
                                zh: self.customInstalled ? "重置" : "模拟安装",
                                en: self.customInstalled ? "Reset" : "Simulate"
                            )) {
                                self.customInstalled.toggle()
                                self.syncStandaloneWindow()
                            }
                            .modifier(PlaygroundAdaptiveCapsuleButtonStyle())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(0.035))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color.primary.opacity(0.07), lineWidth: 1)
                                )
                        )
                    }
                }
            ))
        }

        if includeComplete {
            result.append(.complete(OnboardCompleteContent(
                title: OnboardStrings.text(locale: locale, zh: "一切就绪", en: "You’re All Set"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "点击下方按钮开始使用，随时可在帮助菜单重新打开引导。",
                    en: "Click below to get started. Reopen this guide anytime from the Help menu."
                )
            )))
        }

        if result.isEmpty {
            result.append(.welcome(OnboardWelcomeContent(
                title: OnboardStrings.text(locale: locale, zh: "至少保留一个步骤", en: "Keep at Least One Step"),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    zh: "请在左侧控制台勾选一个或多个步骤。",
                    en: "Toggle one or more steps in the sidebar."
                )
            )))
        }

        return result
    }

    func requestMockPermission(_ kind: MockPermissionKind) {
        mockPermissionTasks[kind]?.cancel()
        if kind == .fullDiskAccess {
            mockFDAStatus = .checking
            syncStandaloneWindow()
            mockPermissionTasks[kind] = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(550))
                guard let self, !Task.isCancelled else { return }
                self.mockFDAStatus = .requiresApproval
                self.syncStandaloneWindow()
                try? await Task.sleep(for: .milliseconds(650))
                guard !Task.isCancelled else { return }
                self.mockFDAStatus = .granted
                self.log("Mock granted: Full Disk Access")
                self.syncStandaloneWindow()
            }
        } else {
            mockAXStatus = .checking
            syncStandaloneWindow()
            mockPermissionTasks[kind] = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(550))
                guard let self, !Task.isCancelled else { return }
                self.mockAXStatus = .granted
                self.log("Mock granted: Accessibility")
                self.syncStandaloneWindow()
            }
        }
    }

    func resetMockPermissions() {
        for task in mockPermissionTasks.values {
            task.cancel()
        }
        mockPermissionTasks.removeAll()
        mockFDAStatus = .notGranted
        mockAXStatus = .notGranted
        log("Mock permission statuses reset")
        syncStandaloneWindow()
    }

    func clampStepIndexAndSync() {
        let steps = makeSteps()
        let maxIndex = max(steps.count - 1, 0)
        if currentStepIndex > maxIndex {
            currentStepIndex = maxIndex
        }
        syncStandaloneWindow()
    }

    func replayIntro() {
        currentStepIndex = 0
        replayIntroToken = UUID()
        syncStandaloneWindow()
        windowController?.selectStep(0)
        windowController?.replayIntro()
    }

    func jumpToComplete() {
        if !includeComplete {
            includeComplete = true
        }
        let steps = makeSteps()
        let lastIndex = max(steps.count - 1, 0)
        currentStepIndex = lastIndex
        replayCelebrationToken = UUID()
        syncStandaloneWindow()
        windowController?.selectStep(lastIndex)
        windowController?.replayCelebration()
    }

    func previewTransition() {
        let steps = makeSteps()
        guard steps.count > 1 else {
            syncStandaloneWindow()
            return
        }
        let next = currentStepIndex + 1 < steps.count ? currentStepIndex + 1 : 0
        currentStepIndex = next
        syncStandaloneWindow()
        windowController?.selectStep(next)
    }

    func handleSpeedChanged() {
        syncStandaloneWindow()
        let steps = makeSteps()
        if let step = steps.indices.contains(currentStepIndex) ? steps[currentStepIndex] : nil,
           step.isComplete
        {
            replayCelebrationToken = UUID()
            windowController?.replayCelebration()
        } else if currentStepIndex == 0 && introStyle != .none {
            replayIntroToken = UUID()
            windowController?.replayIntro()
        }
    }

    func openStandaloneWindow() {
        windowController?.closeWindow()
        let controller = OnboardWindowController(
            steps: makeSteps(),
            configuration: makeConfiguration(),
            windowTitle: "OnboardKit Playground",
            onStepChanged: { [weak self] index, _ in
                self?.currentStepIndex = index
            },
            onCompleted: { [weak self] in
                self?.windowController = nil
                self?.log("Standalone onboarding completed")
            },
            onDismissed: { [weak self] in
                self?.windowController = nil
                self?.log("Standalone onboarding dismissed")
            }
        )
        controller.window?.appearance = appearance.nsAppearance
        windowController = controller
        controller.present(replayIntro: introStyle != .none)
    }

    func syncAppearance() {
        windowController?.window?.appearance = appearance.nsAppearance
    }

    func syncStandaloneWindow() {
        windowController?.update(steps: makeSteps(), configuration: makeConfiguration())
    }

    private func log(_ message: String) {
        statusLog = message
    }
}

struct PlaygroundContentView: View {
    @StateObject private var state = PlaygroundState()

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 280, idealWidth: 310, maxWidth: 340)

            previewStage
                .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
        }
        .preferredColorScheme(state.appearance.colorScheme)
        .onChange(of: state.appearance) { _ in
            state.syncAppearance()
        }
        .onChange(of: state.cardSizePreset) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.showsStepIndicator) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.allowsContinueWithoutRequired) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.simulateReduceMotion) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.locale) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.includeWelcome) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includeHighlights) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includePermissions) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includePreferences) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includeCustom) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includeComplete) { _ in state.clampStepIndexAndSync() }
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                section(title: OnboardStrings.text(locale: state.locale, zh: "通用场景模板", en: "Flow Templates")) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(FlowPreset.allCases) { preset in
                            Button {
                                state.applyPreset(preset)
                            } label: {
                                Text(preset.title(locale: state.locale))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.bordered)
                            .tint(state.activePreset == preset ? .accentColor : .secondary)
                        }
                    }
                }

                section(title: OnboardStrings.text(locale: state.locale, zh: "步骤编排", en: "Step Composer")) {
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "欢迎页 (Welcome)", en: "Welcome"), isOn: $state.includeWelcome)
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "功能介绍 (Highlights)", en: "Highlights"), isOn: $state.includeHighlights)
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "系统权限 (Permissions)", en: "Permissions"), isOn: $state.includePermissions)
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "偏好设置 (Preferences)", en: "Preferences"), isOn: $state.includePreferences)
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "自定义插槽 (Custom)", en: "Custom Slot"), isOn: $state.includeCustom)
                    Toggle(OnboardStrings.text(locale: state.locale, zh: "完成页 (Complete)", en: "Complete"), isOn: $state.includeComplete)
                    Divider()
                    Toggle(
                        OnboardStrings.text(locale: state.locale, zh: "允许跳过必需权限", en: "Allow Skip Required"),
                        isOn: $state.allowsContinueWithoutRequired
                    )
                    Toggle(
                        OnboardStrings.text(locale: state.locale, zh: "显示底部进度点", en: "Show Step Indicator"),
                        isOn: $state.showsStepIndicator
                    )
                }

                section(title: OnboardStrings.text(locale: state.locale, zh: "动画实验室", en: "Animation Lab")) {
                    Picker(
                        OnboardStrings.text(locale: state.locale, zh: "开场动画", en: "Intro"),
                        selection: Binding(
                            get: { state.introStyle },
                            set: { newStyle in
                                state.introStyle = newStyle
                                if newStyle == .none {
                                    state.syncStandaloneWindow()
                                } else {
                                    state.replayIntro()
                                }
                            }
                        )
                    ) {
                        Text(OnboardStrings.text(locale: state.locale, zh: "Liquid Focus (景深拉焦)", en: "Liquid Focus")).tag(OnboardIntroStyle.liquidFocus)
                        Text(OnboardStrings.text(locale: state.locale, zh: "Orbit (星环汇聚)", en: "Orbit (Rings)")).tag(OnboardIntroStyle.orbit)
                        Text(OnboardStrings.text(locale: state.locale, zh: "Shatter (4×4 爆散)", en: "Shatter (4×4)")).tag(OnboardIntroStyle.shatter)
                        Text("None").tag(OnboardIntroStyle.none)
                    }
                    Picker(
                        OnboardStrings.text(locale: state.locale, zh: "完成庆祝", en: "Celebration"),
                        selection: Binding(
                            get: { state.celebrationStyle },
                            set: { newStyle in
                                state.celebrationStyle = newStyle
                                if newStyle == .none {
                                    state.syncStandaloneWindow()
                                } else {
                                    state.jumpToComplete()
                                }
                            }
                        )
                    ) {
                        Text("Confetti (24)").tag(OnboardCelebrationStyle.confetti)
                        Text("Pulse Halo").tag(OnboardCelebrationStyle.pulse)
                        Text("None").tag(OnboardCelebrationStyle.none)
                    }
                    Picker(
                        OnboardStrings.text(locale: state.locale, zh: "翻页转场", en: "Transition"),
                        selection: Binding(
                            get: { state.transitionStyle },
                            set: { newStyle in
                                state.transitionStyle = newStyle
                                state.previewTransition()
                            }
                        )
                    ) {
                        Text("Slide + Fade").tag(OnboardTransitionStyle.slideFade)
                        Text("Fade").tag(OnboardTransitionStyle.fade)
                    }
                    Picker(
                        OnboardStrings.text(locale: state.locale, zh: "动画倍速", en: "Speed"),
                        selection: Binding(
                            get: { state.animationSpeed },
                            set: { newSpeed in
                                state.animationSpeed = newSpeed
                                state.handleSpeedChanged()
                            }
                        )
                    ) {
                        Text("0.5×").tag(0.5)
                        Text("1.0×").tag(1.0)
                        Text("1.5×").tag(1.5)
                    }
                    .pickerStyle(.segmented)
                    Toggle(
                        OnboardStrings.text(locale: state.locale, zh: "模拟减弱动态效果", en: "Simulate Reduce Motion"),
                        isOn: $state.simulateReduceMotion
                    )

                    HStack(spacing: 8) {
                        Button(OnboardStrings.text(locale: state.locale, zh: "重播开场", en: "Replay Intro")) {
                            state.replayIntro()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(OnboardStrings.text(locale: state.locale, zh: "看完成庆祝", en: "Replay Complete")) {
                            state.jumpToComplete()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                section(title: OnboardStrings.text(locale: state.locale, zh: "权限预览", en: "Permission Preview")) {
                    Button(OnboardStrings.text(locale: state.locale, zh: "重置模拟授权状态", en: "Reset Mock Status")) {
                        state.resetMockPermissions()
                    }
                    .controlSize(.small)
                }

                section(title: OnboardStrings.text(locale: state.locale, zh: "外观与尺寸", en: "Appearance & Size")) {
                    Picker(OnboardStrings.text(locale: state.locale, zh: "卡片尺寸", en: "Card Size"), selection: $state.cardSizePreset) {
                        ForEach(CardSizePreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)
                    Picker(OnboardStrings.text(locale: state.locale, zh: "外观", en: "Appearance"), selection: $state.appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title(locale: state.locale)).tag(mode)
                        }
                    }
                    Picker(OnboardStrings.text(locale: state.locale, zh: "语言", en: "Locale"), selection: $state.locale) {
                        Text("简体中文").tag(OnboardLocale.zhHans)
                        Text("English").tag(OnboardLocale.en)
                        Text("System").tag(OnboardLocale.system)
                    }
                }

                Button {
                    state.openStandaloneWindow()
                } label: {
                    Label(
                        OnboardStrings.text(locale: state.locale, zh: "弹出独立引导窗口", en: "Open Standalone Window"),
                        systemImage: "macwindow.badge.plus"
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                if !state.statusLog.isEmpty {
                    Text(state.statusLog)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("OnboardKit Playground")
                .font(.system(size: 16, weight: .bold))
            Text(OnboardStrings.text(
                locale: state.locale,
                zh: "模块化引导流程 · 动效实验室 · 纯预览演示",
                en: "Composable onboarding · Motion lab · Standalone preview"
            ))
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
        }
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
                .font(.system(size: 12.5))
        }
    }

    private var previewStage: some View {
        let steps = state.makeSteps()
        let config = state.makeConfiguration()
        return ZStack {
            LinearGradient(
                colors: [
                    Color.primary.opacity(0.03),
                    Color.accentColor.opacity(0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                OnboardFlowView(
                    steps: steps,
                    configuration: config,
                    currentStepIndex: $state.currentStepIndex,
                    replayIntroToken: state.replayIntroToken,
                    replayCelebrationToken: state.replayCelebrationToken,
                    showsCardChrome: true,
                    onCompleted: {
                        state.statusLog = "Inline preview completed"
                        state.currentStepIndex = 0
                    }
                )
                .animation(.spring(response: 0.3, dampingFraction: 0.85), value: state.cardSizePreset)

                HStack(spacing: 10) {
                    Text(config.resolvedCopy.stepCounter(
                        current: min(state.currentStepIndex, max(steps.count - 1, 0)) + 1,
                        total: max(steps.count, 1)
                    ))
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(state.cardSizePreset.label)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("Intro: \(state.introStyle.rawValue)")
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("Complete: \(state.celebrationStyle.rawValue)")
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("\(String(format: "%.1f", state.animationSpeed))×")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }
}

private struct PlaygroundAdaptiveCapsuleButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
        } else {
            content
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        #else
        content
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        #endif
    }
}
