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
        case .allSteps:
            return OnboardStrings.text(
                locale: locale,
                en: "All Steps (7)",
                zhHans: "全功能 (7 步)",
                zhHant: "全功能 (7 步)",
                ja: "全ステップ (7)",
                ko: "전체 단계 (7)",
                de: "Alle Schritte (7)",
                fr: "Toutes les étapes (7)",
                es: "Todos los pasos (7)"
            )
        case .standard:
            return OnboardStrings.text(
                locale: locale,
                en: "Standard (4)",
                zhHans: "标准向导 (4 步)",
                zhHant: "標準精靈 (4 步)",
                ja: "標準 (4)",
                ko: "표준 (4)",
                de: "Standard (4)",
                fr: "Standard (4)",
                es: "Estándar (4)"
            )
        case .lightweight:
            return OnboardStrings.text(
                locale: locale,
                en: "Light Guide (2)",
                zhHans: "轻量引导 (2 步)",
                zhHant: "輕量引導 (2 步)",
                ja: "ライト (2)",
                ko: "간편 안내 (2)",
                de: "Kompakt (2)",
                fr: "Léger (2)",
                es: "Ligero (2)"
            )
        case .minimal:
            return OnboardStrings.text(
                locale: locale,
                en: "Single Card (1)",
                zhHans: "极简单页 (1 步)",
                zhHant: "極簡單頁 (1 步)",
                ja: "シングル (1)",
                ko: "단일 카드 (1)",
                de: "Einzelkarte (1)",
                fr: "Carte unique (1)",
                es: "Una tarjeta (1)"
            )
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
        case .system:
            return OnboardStrings.text(
                locale: locale,
                en: "System",
                zhHans: "跟随系统",
                zhHant: "跟隨系統",
                ja: "システム",
                ko: "시스템",
                de: "System",
                fr: "Système",
                es: "Sistema"
            )
        case .light:
            return OnboardStrings.text(
                locale: locale,
                en: "Light",
                zhHans: "浅色",
                zhHant: "淺色",
                ja: "ライト",
                ko: "라이트",
                de: "Hell",
                fr: "Clair",
                es: "Claro"
            )
        case .dark:
            return OnboardStrings.text(
                locale: locale,
                en: "Dark",
                zhHans: "深色",
                zhHant: "深色",
                ja: "ダーク",
                ko: "다크",
                de: "Dunkel",
                fr: "Sombre",
                es: "Oscuro"
            )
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
    @Published var includeTasks = true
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

    @Published var locale: OnboardLocale = .system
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

    @Published var simulateBusy = false
    @Published var allowCloseWhileBusy = false
    @Published var taskStatus: OnboardTaskStatus = .pending

    var isBusy: Bool {
        if simulateBusy { return true }
        switch taskStatus {
        case .checking, .running: return true
        case .pending, .completed, .failed: return false
        }
    }

    @Published var statusLog: String = ""

    let demoIcon: NSImage = makeDemoAppIcon()
    private var windowController: OnboardWindowController?
    private var demoTask: Task<Void, Never>?
    private var mockPermissionTasks: [MockPermissionKind: Task<Void, Never>] = [:]

    func applyPreset(_ preset: FlowPreset) {
        activePreset = preset
        switch preset {
        case .allSteps:
            includeWelcome = true
            includeHighlights = true
            includePermissions = true
            includePreferences = true
            includeTasks = true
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
            includeTasks = false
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
            includeTasks = false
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
            includeTasks = false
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
                title: OnboardStrings.text(
                    locale: locale,
                    en: "Welcome to OnboardKit",
                    zhHans: "欢迎使用 OnboardKit",
                    zhHant: "歡迎使用 OnboardKit",
                    ja: "OnboardKit へようこそ",
                    ko: "OnboardKit에 오신 것을 환영합니다",
                    de: "Willkommen bei OnboardKit",
                    fr: "Bienvenue dans OnboardKit",
                    es: "Te damos la bienvenida a OnboardKit"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "Compose native macOS onboarding flows with unified style and motion.",
                    zhHans: "按需拼装你的 macOS 引导流程，统一视觉与动效。",
                    zhHant: "依需求組裝你的 macOS 引導流程，統一視覺與動效。",
                    ja: "統一されたスタイルとモーションで macOS のオンボーディングを構築。",
                    ko: "통일된 스타일과 모션으로 macOS 온보딩을 구성하세요.",
                    de: "Erstelle native macOS-Onboarding-Flows mit einheitlichem Stil.",
                    fr: "Créez des parcours d’accueil macOS natifs et cohérents.",
                    es: "Crea flujos de bienvenida nativos para macOS con estilo unificado."
                ),
                badge: activePreset.title(locale: locale)
            )))
        }

        if includeHighlights {
            result.append(.highlights(OnboardHighlightsContent(
                title: OnboardStrings.text(
                    locale: locale,
                    en: "Highlights",
                    zhHans: "核心能力",
                    zhHant: "核心功能",
                    ja: "主な機能",
                    ko: "주요 기능",
                    de: "Highlights",
                    fr: "Points forts",
                    es: "Aspectos destacados"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "One lightweight package tailored for macOS utilities.",
                    zhHans: "一个库覆盖 macOS 应用常见的首次上手需求。",
                    zhHant: "一個套件涵蓋 macOS App 常見的首次上手需求。",
                    ja: "macOS ユーティリティに最適な軽量パッケージ。",
                    ko: "macOS 유틸리티 앱을 위한 가벼운 패키지.",
                    de: "Ein leichtgewichtiges Paket für macOS-Hilfsprogramme.",
                    fr: "Un paquet léger conçu pour les utilitaires macOS.",
                    es: "Un paquete ligero diseñado para utilidades de macOS."
                ),
                items: [
                    OnboardHighlightItem(
                        id: "composable",
                        icon: .system("square.grid.2x2.fill", tint: .blue),
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Composable Steps",
                            zhHans: "按需组合步骤",
                            zhHant: "依需求組合步驟",
                            ja: "組み合わせ可能なステップ",
                            ko: "조합 가능한 단계",
                            de: "Kombinierbare Schritte",
                            fr: "Étapes modulaires",
                            es: "Pasos componibles"
                        ),
                        description: OnboardStrings.text(
                            locale: locale,
                            en: "Use a single welcome card or a full multi-step wizard.",
                            zhHans: "1 步极简卡片或 7 步完整向导，自由增减与排序。",
                            zhHant: "1 步極簡卡片或 7 步完整精靈，自由增減與排序。",
                            ja: "1枚のカードから複数ステップのウィザードまで自由自在。",
                            ko: "단일 카드부터 다단계 마법사까지 자유롭게 구성하세요.",
                            de: "Von einer Einzelkarte bis zum mehrstufigen Assistenten.",
                            fr: "D’une simple carte à un assistant en plusieurs étapes.",
                            es: "Desde una sola tarjeta hasta un asistente de varios pasos."
                        )
                    ),
                    OnboardHighlightItem(
                        id: "motion",
                        icon: .system("sparkles", tint: .purple),
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Modular Motion",
                            zhHans: "可插拔动效",
                            zhHant: "可插拔動效",
                            ja: "モジュール式モーション",
                            ko: "모듈형 모션",
                            de: "Modulare Animationen",
                            fr: "Animations modulaires",
                            es: "Animaciones modulares"
                        ),
                        description: OnboardStrings.text(
                            locale: locale,
                            en: "Orbit, Liquid Focus, Shatter, Confetti, Pulse, or zero-delay None.",
                            zhHans: "Orbit、Liquid Focus、Shatter、Confetti、Pulse 或无动画。",
                            zhHant: "Orbit、Liquid Focus、Shatter、Confetti、Pulse 或無動畫。",
                            ja: "Orbit、Liquid Focus、Shatter、Confetti、Pulse、またはなし。",
                            ko: "Orbit, Liquid Focus, Shatter, Confetti, Pulse 또는 없음.",
                            de: "Orbit, Liquid Focus, Shatter, Confetti, Pulse oder Ohne.",
                            fr: "Orbit, Liquid Focus, Shatter, Confetti, Pulse ou Aucune.",
                            es: "Orbit, Liquid Focus, Shatter, Confetti, Pulse o Ninguna."
                        )
                    ),
                    OnboardHighlightItem(
                        id: "grantkit",
                        icon: .system("lock.shield.fill", tint: .green),
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "GrantKit Ready",
                            zhHans: "与 GrantKit 配合",
                            zhHant: "與 GrantKit 配合",
                            ja: "GrantKit 対応",
                            ko: "GrantKit 연동",
                            de: "Bereit für GrantKit",
                            fr: "Prêt pour GrantKit",
                            es: "Compatible con GrantKit"
                        ),
                        description: OnboardStrings.text(
                            locale: locale,
                            en: "Decoupled design that pairs smoothly with side-docked guidance.",
                            zhHans: "不强绑定依赖，授权时无缝唤起侧边伴随引导。",
                            zhHant: "無強綁定相依性，授權時無縫喚起側邊伴隨引導。",
                            ja: "疎結合設計で、サイドガイドとスムーズに連携します。",
                            ko: "낮은 결합도로 측면 안내 패널과 매끄럽게 연동됩니다.",
                            de: "Entkoppeltes Design für nahtlose Seitenanleitungen.",
                            fr: "Conception découplée idéale avec le guide latéral.",
                            es: "Diseño desacoplado que se integra con la guía lateral."
                        )
                    )
                ],
                footnote: OnboardStrings.text(
                    locale: locale,
                    en: "All animations respect macOS Reduce Motion automatically.",
                    zhHans: "所有动效都会自动尊重系统「减弱动态效果」设置。",
                    zhHant: "所有動效都會自動遵循系統「減少動態效果」設定。",
                    ja: "すべてのアニメーションは「視差効果を減らす」に対応します。",
                    ko: "모든 애니메이션은 ‘동작 줄이기’ 설정을 자동으로 따릅니다.",
                    de: "Alle Animationen beachten automatisch „Bewegung reduzieren“.",
                    fr: "Les animations respectent automatiquement « Réduire les animations ».",
                    es: "Todas las animaciones respetan «Reducir movimiento»."
                )
            )))
        }

        if includePermissions {
            result.append(.permissions(OnboardPermissionsContent(
                title: OnboardStrings.text(
                    locale: locale,
                    en: "Permissions",
                    zhHans: "系统权限",
                    zhHant: "系統權限",
                    ja: "権限",
                    ko: "권한",
                    de: "Berechtigungen",
                    fr: "Autorisations",
                    es: "Permisos"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "Mock preview mode. Click Grant to preview state transitions.",
                    zhHans: "当前为纯预览 Mock 模式，点击按钮体验状态与动效变化。",
                    zhHant: "目前為純預覽 Mock 模式，按一下按鈕體驗狀態與動效變化。",
                    ja: "モックプレビューモードです。「許可」で状態遷移を確認できます。",
                    ko: "모의 미리보기 모드입니다. ‘허용’을 눌러 상태 전환을 확인하세요.",
                    de: "Vorschaumodus. Klicke auf „Erlauben“, um Übergänge zu testen.",
                    fr: "Mode aperçu simulé. Cliquez sur « Autoriser » pour tester.",
                    es: "Modo de vista previa. Pulsa «Permitir» para probar los estados."
                ),
                items: [
                    OnboardPermissionItem(
                        id: "fda",
                        icon: .system("internaldrive.fill"),
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Full Disk Access",
                            zhHans: "完全磁盘访问权限",
                            zhHant: "完全取用磁碟",
                            ja: "フルディスクアクセス",
                            ko: "전체 디스크 접근 권한",
                            de: "Festplattenvollzugriff",
                            fr: "Accès complet au disque",
                            es: "Acceso total al disco"
                        ),
                        description: OnboardStrings.text(
                            locale: locale,
                            en: "Used to read protected local data directories.",
                            zhHans: "用于读取受保护的本地数据目录。",
                            zhHant: "用於讀取受保護的本機資料目錄。",
                            ja: "保護されたローカルデータフォルダを読み取るために使用します。",
                            ko: "보호된 로컬 데이터 폴더를 읽는 데 사용됩니다.",
                            de: "Zum Lesen geschützter lokaler Datenverzeichnisse.",
                            fr: "Utilisé pour lire les dossiers locaux protégés.",
                            es: "Se usa para leer directorios locales protegidos."
                        ),
                        isRequired: !allowsContinueWithoutRequired,
                        status: mockFDAStatus,
                        onRequest: { [weak self] in
                            self?.requestMockPermission(.fullDiskAccess)
                        }
                    ),
                    OnboardPermissionItem(
                        id: "ax",
                        icon: .system("hand.raised.fill"),
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Accessibility",
                            zhHans: "辅助功能",
                            zhHant: "輔助使用",
                            ja: "アクセシビリティ",
                            ko: "손쉬운 사용",
                            de: "Bedienungshilfen",
                            fr: "Accessibilité",
                            es: "Accesibilidad"
                        ),
                        description: OnboardStrings.text(
                            locale: locale,
                            en: "Used to manage windows, auto-paste, or run actions.",
                            zhHans: "用于控制窗口、自动粘贴或触发快捷动作。",
                            zhHant: "用於控制視窗、自動貼上或觸發快速動作。",
                            ja: "ウィンドウ操作、自動ペースト、アクション実行に使用します。",
                            ko: "창 관리, 자동 붙여넣기 및 동작 실행에 사용됩니다.",
                            de: "Zum Steuern von Fenstern, Einfügen oder für Aktionen.",
                            fr: "Pour gérer les fenêtres, coller ou lancer des actions.",
                            es: "Para gestionar ventanas, pegar o ejecutar acciones."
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
                title: OnboardStrings.text(
                    locale: locale,
                    en: "Settings",
                    zhHans: "设置",
                    zhHant: "設定",
                    ja: "設定",
                    ko: "설정",
                    de: "Einstellungen",
                    fr: "Réglages",
                    es: "Ajustes"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "Choose your defaults. You can change these anytime in Settings.",
                    zhHans: "调整常用默认选项，之后随时可在设置中修改。",
                    zhHant: "調整常用預設選項，之後隨時可在設定中修改。",
                    ja: "既定値を選択します。後から設定で変更できます。",
                    ko: "기본값을 선택하세요. 설정에서 언제든 변경할 수 있습니다.",
                    de: "Wähle deine Standards. Jederzeit in den Einstellungen änderbar.",
                    fr: "Choisissez vos préférences. Modifiables dans les Réglages.",
                    es: "Elige tus preferencias. Puedes cambiarlas en Ajustes."
                ),
                items: [
                    .toggle(
                        id: "login",
                        systemImage: "power.circle",
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Open at Login",
                            zhHans: "登录时打开",
                            zhHant: "在登入時打開",
                            ja: "ログイン時に開く",
                            ko: "로그인 시 열기",
                            de: "Bei der Anmeldung öffnen",
                            fr: "Ouvrir avec la session",
                            es: "Abrir al iniciar sesión"
                        ),
                        subtitle: OnboardStrings.text(
                            locale: locale,
                            en: "Keep ready in your menu bar.",
                            zhHans: "在菜单栏静默待命，随时可用。",
                            zhHant: "在選單列靜默待命，隨時可用。",
                            ja: "メニューバーでいつでも待機します。",
                            ko: "메뉴 막대에서 바로 사용할 수 있게 유지합니다.",
                            de: "Bleibt in der Menüleiste bereit.",
                            fr: "Reste prêt dans la barre des menus.",
                            es: "Mantener lista en la barra de menús."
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
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Auto-Paste Result",
                            zhHans: "自动填充结果",
                            zhHant: "自動填入結果",
                            ja: "結果を自動ペースト",
                            ko: "결과 자동 붙여넣기",
                            de: "Ergebnis automatisch einfügen",
                            fr: "Coller automatiquement le résultat",
                            es: "Pegar resultado automáticamente"
                        ),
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
                        title: OnboardStrings.text(
                            locale: locale,
                            en: "Update Check",
                            zhHans: "检查更新频率",
                            zhHant: "檢查更新頻率",
                            ja: "アップデート確認",
                            ko: "업데이트 확인",
                            de: "Updates prüfen",
                            fr: "Mises à jour",
                            es: "Buscar actualizaciones"
                        ),
                        subtitle: nil,
                        options: [
                            OnboardPickerOption(
                                id: "daily",
                                title: OnboardStrings.text(
                                    locale: locale,
                                    en: "Daily",
                                    zhHans: "每天",
                                    zhHant: "每天",
                                    ja: "毎日",
                                    ko: "매일",
                                    de: "Täglich",
                                    fr: "Quotidien",
                                    es: "Diario"
                                )
                            ),
                            OnboardPickerOption(
                                id: "weekly",
                                title: OnboardStrings.text(
                                    locale: locale,
                                    en: "Weekly",
                                    zhHans: "每周",
                                    zhHant: "每週",
                                    ja: "毎週",
                                    ko: "매주",
                                    de: "Wöchentlich",
                                    fr: "Hebdomadaire",
                                    es: "Semanal"
                                )
                            ),
                            OnboardPickerOption(
                                id: "manual",
                                title: OnboardStrings.text(
                                    locale: locale,
                                    en: "Manual",
                                    zhHans: "仅手动",
                                    zhHant: "僅手動",
                                    ja: "手動のみ",
                                    ko: "수동만",
                                    de: "Manuell",
                                    fr: "Manuel",
                                    es: "Manual"
                                )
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

        if includeTasks {
            result.append(.tasks(OnboardTasksContent(
                title: "Setup Tasks",
                subtitle: "Run the simulated setup to continue.",
                items: [
                    OnboardTaskItem(
                        id: "setup",
                        icon: .system("shippingbox.fill"),
                        title: "Prepare the workspace",
                        detail: "Check prerequisites and show progress while the workspace is prepared.",
                        status: taskStatus,
                        isRequired: true,
                        primaryAction: OnboardTaskAction("Run Setup", isEnabled: !isBusy) { [weak self] in
                            self?.runDemoTask()
                        },
                        secondaryAction: OnboardTaskAction("Cancel", isEnabled: demoTask != nil) { [weak self] in
                            self?.cancelDemoTask()
                        }
                    ),
                    OnboardTaskItem(
                        id: "optional",
                        icon: .image(demoIcon),
                        title: "Import sample preferences",
                        detail: "The sample file is unavailable. You can continue without importing it.",
                        status: .failed
                    )
                ]
            )))
        }

        if includeCustom {
            result.append(.custom(
                id: "custom-slot",
                OnboardCustomContent(
                    title: OnboardStrings.text(
                        locale: locale,
                        en: "Custom Slot",
                        zhHans: "自定义插槽",
                        zhHant: "自訂插槽",
                        ja: "カスタムスロット",
                        ko: "사용자 정의 슬롯",
                        de: "Eigener Bereich",
                        fr: "Bloc personnalisé",
                        es: "Sección personalizada"
                    ),
                    subtitle: OnboardStrings.text(
                        locale: locale,
                        en: "Ideal for environment checks, setup tasks, or any custom step.",
                        zhHans: "适合环境检测、依赖安装或其他宿主专属步骤。",
                        zhHant: "適合環境偵測、相依套件安裝或其他專屬步驟。",
                        ja: "環境チェックやセットアップ処理に最適です。",
                        ko: "환경 확인이나 설치 작업 등 전용 단계에 적합합니다.",
                        de: "Ideal für Umgebungsprüfungen oder eigene Schritte.",
                        fr: "Idéal pour les vérifications ou étapes personnalisées.",
                        es: "Ideal para comprobaciones o pasos personalizados."
                    ),
                    canContinue: true
                ) {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: self.customInstalled ? "checkmark.seal.fill" : "shippingbox.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(self.customInstalled ? Color.green : Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(
                                    self.customInstalled
                                        ? OnboardStrings.text(
                                            locale: self.locale,
                                            en: "Components Ready",
                                            zhHans: "组件已就绪",
                                            zhHant: "元件已就緒",
                                            ja: "コンポーネント準備完了",
                                            ko: "구성 요소 준비됨",
                                            de: "Komponenten bereit",
                                            fr: "Composants prêts",
                                            es: "Componentes listos"
                                        )
                                        : OnboardStrings.text(
                                            locale: self.locale,
                                            en: "Environment Check",
                                            zhHans: "运行环境检查",
                                            zhHant: "執行環境檢查",
                                            ja: "環境チェック",
                                            ko: "환경 확인",
                                            de: "Umgebungsprüfung",
                                            fr: "Vérification de l’environnement",
                                            es: "Comprobación de entorno"
                                        )
                                )
                                .font(.system(size: 13.5, weight: .semibold))
                                Text(
                                    OnboardStrings.text(
                                        locale: self.locale,
                                        en: "Embed any host-owned SwiftUI view here.",
                                        zhHans: "这里可以嵌入任意宿主 SwiftUI 视图。",
                                        zhHant: "這裡可嵌入任意宿主 SwiftUI 檢視。",
                                        ja: "任意の SwiftUI ビューを埋め込めます。",
                                        ko: "원하는 SwiftUI 뷰를 여기에 삽입할 수 있습니다.",
                                        de: "Bette hier beliebige SwiftUI-Views ein.",
                                        fr: "Intégrez n’importe quelle vue SwiftUI ici.",
                                        es: "Inserta cualquier vista SwiftUI aquí."
                                    )
                                )
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(
                                self.customInstalled
                                    ? OnboardStrings.text(
                                        locale: self.locale,
                                        en: "Reset",
                                        zhHans: "重置",
                                        zhHant: "重設",
                                        ja: "リセット",
                                        ko: "재설정",
                                        de: "Zurücksetzen",
                                        fr: "Réinitialiser",
                                        es: "Restablecer"
                                    )
                                    : OnboardStrings.text(
                                        locale: self.locale,
                                        en: "Simulate",
                                        zhHans: "模拟安装",
                                        zhHant: "模擬安裝",
                                        ja: "シミュレート",
                                        ko: "시뮬레이션",
                                        de: "Simulieren",
                                        fr: "Simuler",
                                        es: "Simular"
                                    )
                            ) {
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
                title: OnboardStrings.text(
                    locale: locale,
                    en: "You’re All Set",
                    zhHans: "一切就绪",
                    zhHant: "一切就緒",
                    ja: "準備完了",
                    ko: "모든 준비 완료",
                    de: "Alles bereit",
                    fr: "Tout est prêt",
                    es: "Todo listo"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "Click below to get started. Reopen this guide anytime from the Help menu.",
                    zhHans: "点击下方按钮开始使用，随时可在帮助菜单重新打开引导。",
                    zhHant: "按一下下方按鈕開始使用，隨時可在「輔助說明」選單重新打開。",
                    ja: "下のボタンで開始します。ヘルプメニューからいつでも開けます。",
                    ko: "아래 버튼을 눌러 시작하세요. 도움말 메뉴에서 언제든 다시 열 수 있습니다.",
                    de: "Klicke unten zum Starten. Jederzeit über das Hilfe-Menü verfügbar.",
                    fr: "Cliquez ci-dessous pour commencer. Disponible dans le menu Aide.",
                    es: "Pulsa abajo para empezar. Disponible siempre en el menú Ayuda."
                )
            )))
        }

        if result.isEmpty {
            result.append(.welcome(OnboardWelcomeContent(
                title: OnboardStrings.text(
                    locale: locale,
                    en: "Keep at Least One Step",
                    zhHans: "至少保留一个步骤",
                    zhHant: "至少保留一個步驟",
                    ja: "ステップを1つ以上選択",
                    ko: "최소 한 단계 유지",
                    de: "Mindestens ein Schritt",
                    fr: "Gardez au moins une étape",
                    es: "Mantén al menos un paso"
                ),
                subtitle: OnboardStrings.text(
                    locale: locale,
                    en: "Toggle one or more steps in the sidebar.",
                    zhHans: "请在左侧控制台勾选一个或多个步骤。",
                    zhHant: "請在左側控制台勾選一個或多個步驟。",
                    ja: "サイドバーで1つ以上のステップを有効にしてください。",
                    ko: "사이드바에서 하나 이상의 단계를 선택하세요.",
                    de: "Aktiviere mindestens einen Schritt in der Seitenleiste.",
                    fr: "Activez une ou plusieurs étapes dans la barre latérale.",
                    es: "Activa uno o más pasos en la barra lateral."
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
                self.log(OnboardStrings.text(
                    locale: self.locale,
                    en: "Mock granted: Full Disk Access",
                    zhHans: "模拟已授权：完全磁盘访问权限",
                    zhHant: "模擬已授權：完全取用磁碟",
                    ja: "モック許可：フルディスクアクセス",
                    ko: "모의 허용됨: 전체 디스크 접근 권한",
                    de: "Mock erlaubt: Festplattenvollzugriff",
                    fr: "Simulé autorisé : Accès complet au disque",
                    es: "Simulado permitido: Acceso total al disco"
                ))
                self.syncStandaloneWindow()
            }
        } else {
            mockAXStatus = .checking
            syncStandaloneWindow()
            mockPermissionTasks[kind] = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(550))
                guard let self, !Task.isCancelled else { return }
                self.mockAXStatus = .granted
                self.log(OnboardStrings.text(
                    locale: self.locale,
                    en: "Mock granted: Accessibility",
                    zhHans: "模拟已授权：辅助功能",
                    zhHant: "模擬已授權：輔助使用",
                    ja: "モック許可：アクセシビリティ",
                    ko: "모의 허용됨: 손쉬운 사용",
                    de: "Mock erlaubt: Bedienungshilfen",
                    fr: "Simulé autorisé : Accessibilité",
                    es: "Simulado permitido: Accesibilidad"
                ))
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
        log(OnboardStrings.text(
            locale: locale,
            en: "Mock permission statuses reset",
            zhHans: "已重置模拟授权状态",
            zhHant: "已重設模擬授權狀態",
            ja: "モック権限ステータスをリセットしました",
            ko: "모의 권한 상태가 재설정됨",
            de: "Mock-Berechtigungsstatus zurückgesetzt",
            fr: "Statuts simulés réinitialisés",
            es: "Estados de permisos simulados restablecidos"
        ))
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

    private func runDemoTask() {
        demoTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(350))
                self?.setDemoTaskStatus(.running(progress: nil))
                try await Task.sleep(for: .milliseconds(350))
                for tick in 0...10 {
                    self?.setDemoTaskStatus(.running(progress: Double(tick) / 10))
                    try await Task.sleep(for: .milliseconds(120))
                }
                self?.demoTask = nil
                self?.setDemoTaskStatus(.completed)
            } catch {
                // Cancellation is reflected synchronously by cancelDemoTask().
            }
        }
        setDemoTaskStatus(.checking)
    }

    private func cancelDemoTask() {
        demoTask?.cancel()
        demoTask = nil
        setDemoTaskStatus(.pending)
    }

    private func setDemoTaskStatus(_ status: OnboardTaskStatus) {
        taskStatus = status
        syncStandaloneWindow()
    }

    func requestStandaloneClose() {
        windowController?.requestClose()
    }

    func openStandaloneWindow() {
        if let windowController {
            windowController.bringToFront()
            return
        }
        let controller = OnboardWindowController(
            steps: makeSteps(),
            configuration: makeConfiguration(),
            windowTitle: "OnboardKit Playground",
            onStepChanged: { [weak self] index, _ in
                self?.currentStepIndex = index
            },
            onCompleted: { [weak self] in
                guard let self else { return }
                self.windowController = nil
                self.log(OnboardStrings.text(
                    locale: self.locale,
                    en: "Standalone onboarding completed",
                    zhHans: "独立引导窗口已完成",
                    zhHant: "獨立引導視窗已完成",
                    ja: "独立オンボーディングが完了しました",
                    ko: "독립 온보딩이 완료됨",
                    de: "Eigenständiges Onboarding abgeschlossen",
                    fr: "Accueil autonome terminé",
                    es: "Bienvenida independiente completada"
                ))
            },
            shouldClose: { [weak self] isBusy in
                let allowed = !isBusy || self?.allowCloseWhileBusy == true
                if !allowed { self?.log("Standalone close blocked while busy") }
                return allowed
            },
            onDismissed: { [weak self] in
                guard let self else { return }
                self.windowController = nil
                self.log(OnboardStrings.text(
                    locale: self.locale,
                    en: "Standalone onboarding dismissed",
                    zhHans: "独立引导窗口已关闭",
                    zhHant: "獨立引導視窗已關閉",
                    ja: "独立オンボーディングを閉じました",
                    ko: "독립 온보딩이 닫힘",
                    de: "Eigenständiges Onboarding geschlossen",
                    fr: "Accueil autonome fermé",
                    es: "Bienvenida independiente cerrada"
                ))
            }
        )
        controller.window?.appearance = appearance.nsAppearance
        windowController = controller
        syncStandaloneWindow()
        controller.present(replayIntro: introStyle != .none)
    }

    func syncAppearance() {
        windowController?.window?.appearance = appearance.nsAppearance
    }

    func syncStandaloneWindow() {
        windowController?.update(steps: makeSteps(), isBusy: isBusy, configuration: makeConfiguration())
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
        .onChange(of: state.includeTasks) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.simulateBusy) { _ in state.syncStandaloneWindow() }
        .onChange(of: state.includeCustom) { _ in state.clampStepIndexAndSync() }
        .onChange(of: state.includeComplete) { _ in state.clampStepIndexAndSync() }
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                section(title: OnboardStrings.text(
                    locale: state.locale,
                    en: "Flow Templates",
                    zhHans: "通用场景模板",
                    zhHant: "通用場景範本",
                    ja: "フローテンプレート",
                    ko: "플로우 템플릿",
                    de: "Vorlagen",
                    fr: "Modèles de parcours",
                    es: "Plantillas de flujo"
                )) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(FlowPreset.allCases) { preset in
                            Button {
                                state.applyPreset(preset)
                            } label: {
                                Text(preset.title(locale: state.locale))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.bordered)
                            .tint(state.activePreset == preset ? .accentColor : .secondary)
                        }
                    }
                }

                section(title: OnboardStrings.text(
                    locale: state.locale,
                    en: "Step Composer",
                    zhHans: "步骤编排",
                    zhHant: "步驟編排",
                    ja: "ステップ構成",
                    ko: "단계 구성",
                    de: "Schritte",
                    fr: "Étapes",
                    es: "Pasos"
                )) {
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Welcome",
                            zhHans: "欢迎页 (Welcome)",
                            zhHant: "歡迎頁 (Welcome)",
                            ja: "ようこそ (Welcome)",
                            ko: "환영 (Welcome)",
                            de: "Willkommen",
                            fr: "Bienvenue",
                            es: "Bienvenida"
                        ),
                        isOn: $state.includeWelcome
                    )
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Highlights",
                            zhHans: "功能介绍 (Highlights)",
                            zhHant: "功能介紹 (Highlights)",
                            ja: "主な機能 (Highlights)",
                            ko: "주요 기능 (Highlights)",
                            de: "Highlights",
                            fr: "Points forts",
                            es: "Aspectos destacados"
                        ),
                        isOn: $state.includeHighlights
                    )
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Permissions",
                            zhHans: "系统权限 (Permissions)",
                            zhHant: "系統權限 (Permissions)",
                            ja: "権限 (Permissions)",
                            ko: "권한 (Permissions)",
                            de: "Berechtigungen",
                            fr: "Autorisations",
                            es: "Permisos"
                        ),
                        isOn: $state.includePermissions
                    )
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Settings",
                            zhHans: "设置 (Settings)",
                            zhHant: "設定 (Settings)",
                            ja: "設定 (Settings)",
                            ko: "설정 (Settings)",
                            de: "Einstellungen",
                            fr: "Réglages",
                            es: "Ajustes"
                        ),
                        isOn: $state.includePreferences
                    )
                    Toggle("Tasks", isOn: $state.includeTasks)
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Custom Slot",
                            zhHans: "自定义插槽 (Custom)",
                            zhHant: "自訂插槽 (Custom)",
                            ja: "カスタムスロット (Custom)",
                            ko: "사용자 정의 슬롯 (Custom)",
                            de: "Eigener Bereich",
                            fr: "Bloc personnalisé",
                            es: "Sección personalizada"
                        ),
                        isOn: $state.includeCustom
                    )
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Complete",
                            zhHans: "完成页 (Complete)",
                            zhHant: "完成頁 (Complete)",
                            ja: "完了 (Complete)",
                            ko: "완료 (Complete)",
                            de: "Abschluss",
                            fr: "Terminé",
                            es: "Completado"
                        ),
                        isOn: $state.includeComplete
                    )
                    Divider()
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Allow Skip Required",
                            zhHans: "允许跳过必需权限",
                            zhHant: "允許略過必需權限",
                            ja: "必須権限のスキップを許可",
                            ko: "필수 권한 건너뛰기 허용",
                            de: "Überspringen erlauben",
                            fr: "Autoriser à ignorer",
                            es: "Permitir omitir requeridos"
                        ),
                        isOn: $state.allowsContinueWithoutRequired
                    )
                    Toggle(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Show Step Indicator",
                            zhHans: "显示底部进度点",
                            zhHant: "顯示底部進度點",
                            ja: "ステップインジケータを表示",
                            ko: "단계 표시기 보기",
                            de: "Fortschrittspunkte anzeigen",
                            fr: "Afficher les indicateurs",
                            es: "Mostrar indicador de pasos"
                        ),
                        isOn: $state.showsStepIndicator
                    )
                }

                section(title: OnboardStrings.text(
                    locale: state.locale,
                    en: "Animation Lab",
                    zhHans: "动画实验室",
                    zhHant: "動畫實驗室",
                    ja: "アニメーションラボ",
                    ko: "애니메이션 랩",
                    de: "Animations-Labor",
                    fr: "Labo d’animations",
                    es: "Laboratorio de animación"
                )) {
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Intro",
                            zhHans: "开场动画",
                            zhHant: "開場動畫",
                            ja: "イントロ",
                            ko: "인트로",
                            de: "Intro",
                            fr: "Intro",
                            es: "Inicio"
                        ),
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
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Liquid Focus",
                            zhHans: "Liquid Focus (景深拉焦)",
                            zhHant: "Liquid Focus (景深拉焦)",
                            ja: "Liquid Focus",
                            ko: "Liquid Focus",
                            de: "Liquid Focus",
                            fr: "Liquid Focus",
                            es: "Liquid Focus"
                        )).tag(OnboardIntroStyle.liquidFocus)
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Orbit (Rings)",
                            zhHans: "Orbit (星环汇聚)",
                            zhHant: "Orbit (星環匯聚)",
                            ja: "Orbit",
                            ko: "Orbit",
                            de: "Orbit",
                            fr: "Orbit",
                            es: "Orbit"
                        )).tag(OnboardIntroStyle.orbit)
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Shatter (4×4)",
                            zhHans: "Shatter (4×4 爆散)",
                            zhHant: "Shatter (4×4 爆散)",
                            ja: "Shatter (4×4)",
                            ko: "Shatter (4×4)",
                            de: "Shatter (4×4)",
                            fr: "Shatter (4×4)",
                            es: "Shatter (4×4)"
                        )).tag(OnboardIntroStyle.shatter)
                        Text(noneLabel).tag(OnboardIntroStyle.none)
                    }
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Celebration",
                            zhHans: "完成庆祝",
                            zhHant: "完成慶祝",
                            ja: "完了エフェクト",
                            ko: "완료 효과",
                            de: "Abschlusseffekt",
                            fr: "Célébration",
                            es: "Celebración"
                        ),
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
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Confetti (24)",
                            zhHans: "彩纸庆祝 (24)",
                            zhHant: "彩紙慶祝 (24)",
                            ja: "紙吹雪 (24)",
                            ko: "색종이 조각 (24)",
                            de: "Konfetti (24)",
                            fr: "Confettis (24)",
                            es: "Confeti (24)"
                        )).tag(OnboardCelebrationStyle.confetti)
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Pulse Halo",
                            zhHans: "光环脉冲",
                            zhHant: "光環脈衝",
                            ja: "パルスリング",
                            ko: "펄스 링",
                            de: "Puls-Halo",
                            fr: "Halo pulsé",
                            es: "Halo pulsante"
                        )).tag(OnboardCelebrationStyle.pulse)
                        Text(noneLabel).tag(OnboardCelebrationStyle.none)
                    }
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Transition",
                            zhHans: "翻页转场",
                            zhHant: "翻頁轉場",
                            ja: "トランジション",
                            ko: "전환 효과",
                            de: "Übergang",
                            fr: "Transition",
                            es: "Transición"
                        ),
                        selection: Binding(
                            get: { state.transitionStyle },
                            set: { newStyle in
                                state.transitionStyle = newStyle
                                state.previewTransition()
                            }
                        )
                    ) {
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Slide + Fade",
                            zhHans: "滑动 + 渐隐",
                            zhHant: "滑動 + 漸隱",
                            ja: "スライド + フェード",
                            ko: "슬라이드 + 페이드",
                            de: "Gleiten + Einblenden",
                            fr: "Glissement + Fondu",
                            es: "Deslizar + Fundido"
                        )).tag(OnboardTransitionStyle.slideFade)
                        Text(OnboardStrings.text(
                            locale: state.locale,
                            en: "Fade",
                            zhHans: "渐隐",
                            zhHant: "漸隱",
                            ja: "フェード",
                            ko: "페이드",
                            de: "Einblenden",
                            fr: "Fondu",
                            es: "Fundido"
                        )).tag(OnboardTransitionStyle.fade)
                    }
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Speed",
                            zhHans: "动画倍速",
                            zhHant: "動畫倍速",
                            ja: "再生速度",
                            ko: "속도",
                            de: "Tempo",
                            fr: "Vitesse",
                            es: "Velocidad"
                        ),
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
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Simulate Reduce Motion",
                            zhHans: "模拟减弱动态效果",
                            zhHant: "模擬減少動態效果",
                            ja: "視差効果を減らすをシミュレート",
                            ko: "동작 줄이기 시뮬레이션",
                            de: "Bewegung reduzieren simulieren",
                            fr: "Simuler la réduction d’animations",
                            es: "Simular reducir movimiento"
                        ),
                        isOn: $state.simulateReduceMotion
                    )

                    HStack(spacing: 8) {
                        Button(
                            OnboardStrings.text(
                                locale: state.locale,
                                en: "Replay Intro",
                                zhHans: "重播开场",
                                zhHant: "重播開場",
                                ja: "イントロ再生",
                                ko: "인트로 다시 보기",
                                de: "Intro abspielen",
                                fr: "Rejouer l’intro",
                                es: "Repetir inicio"
                            )
                        ) {
                            state.replayIntro()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(
                            OnboardStrings.text(
                                locale: state.locale,
                                en: "Replay Complete",
                                zhHans: "看完成庆祝",
                                zhHant: "看完成慶祝",
                                ja: "完了を再生",
                                ko: "완료 효과 보기",
                                de: "Abschluss zeigen",
                                fr: "Voir la fin",
                                es: "Ver final"
                            )
                        ) {
                            state.jumpToComplete()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                section(title: OnboardStrings.text(
                    locale: state.locale,
                    en: "Permission Preview",
                    zhHans: "权限预览",
                    zhHant: "權限預覽",
                    ja: "権限プレビュー",
                    ko: "권한 미리보기",
                    de: "Berechtigungsvorschau",
                    fr: "Aperçu des autorisations",
                    es: "Vista previa de permisos"
                )) {
                    Button(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Reset Mock Status",
                            zhHans: "重置模拟授权状态",
                            zhHant: "重設模擬授權狀態",
                            ja: "モック状態をリセット",
                            ko: "모의 상태 재설정",
                            de: "Mock-Status zurücksetzen",
                            fr: "Réinitialiser le statut simulé",
                            es: "Restablecer estado simulado"
                        )
                    ) {
                        state.resetMockPermissions()
                    }
                    .controlSize(.small)
                }

                section(title: OnboardStrings.text(
                    locale: state.locale,
                    en: "Appearance & Size",
                    zhHans: "外观与尺寸",
                    zhHant: "外觀與尺寸",
                    ja: "外観とサイズ",
                    ko: "화면 모드 및 크기",
                    de: "Erscheinungsbild & Größe",
                    fr: "Apparence et taille",
                    es: "Apariencia y tamaño"
                )) {
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Card Size",
                            zhHans: "卡片尺寸",
                            zhHant: "卡片尺寸",
                            ja: "カードサイズ",
                            ko: "카드 크기",
                            de: "Kartengröße",
                            fr: "Taille de la carte",
                            es: "Tamaño"
                        ),
                        selection: $state.cardSizePreset
                    ) {
                        ForEach(CardSizePreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Appearance",
                            zhHans: "外观",
                            zhHant: "外觀",
                            ja: "外観",
                            ko: "화면 모드",
                            de: "Erscheinungsbild",
                            fr: "Apparence",
                            es: "Apariencia"
                        ),
                        selection: $state.appearance
                    ) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title(locale: state.locale)).tag(mode)
                        }
                    }
                    Picker(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Language",
                            zhHans: "语言",
                            zhHant: "語言",
                            ja: "言語",
                            ko: "언어",
                            de: "Sprache",
                            fr: "Langue",
                            es: "Idioma"
                        ),
                        selection: $state.locale
                    ) {
                        ForEach(OnboardLocale.allCases) { item in
                            Text(item.displayName(in: state.locale)).tag(item)
                        }
                    }
                }

                Toggle("Simulate Busy", isOn: $state.simulateBusy)
                Toggle("Allow Close While Busy", isOn: $state.allowCloseWhileBusy)
                Button("Request Standalone Close", action: state.requestStandaloneClose)

                Button {
                    state.openStandaloneWindow()
                } label: {
                    Label(
                        OnboardStrings.text(
                            locale: state.locale,
                            en: "Open Standalone Window",
                            zhHans: "弹出独立引导窗口",
                            zhHant: "彈出獨立引導視窗",
                            ja: "独立ウィンドウを開く",
                            ko: "독립 창 열기",
                            de: "Eigenständiges Fenster öffnen",
                            fr: "Ouvrir en fenêtre autonome",
                            es: "Abrir ventana independiente"
                        ),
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

    private var noneLabel: String {
        OnboardStrings.text(
            locale: state.locale,
            en: "None",
            zhHans: "无",
            zhHant: "無",
            ja: "なし",
            ko: "없음",
            de: "Ohne",
            fr: "Aucune",
            es: "Ninguna"
        )
    }

    private func introStyleLabel(_ style: OnboardIntroStyle) -> String {
        switch style {
        case .liquidFocus: "Liquid Focus"
        case .orbit: "Orbit"
        case .shatter: "Shatter"
        case .none: noneLabel
        }
    }

    private func celebrationStyleLabel(_ style: OnboardCelebrationStyle) -> String {
        switch style {
        case .confetti:
            OnboardStrings.text(
                locale: state.locale,
                en: "Confetti",
                zhHans: "彩纸庆祝",
                zhHant: "彩紙慶祝",
                ja: "紙吹雪",
                ko: "색종이 조각",
                de: "Konfetti",
                fr: "Confettis",
                es: "Confeti"
            )
        case .pulse:
            OnboardStrings.text(
                locale: state.locale,
                en: "Pulse",
                zhHans: "光环脉冲",
                zhHant: "光環脈衝",
                ja: "パルス",
                ko: "펄스",
                de: "Puls",
                fr: "Pulsation",
                es: "Pulso"
            )
        case .none:
            noneLabel
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("OnboardKit Playground")
                .font(.system(size: 16, weight: .bold))
            Text(
                OnboardStrings.text(
                    locale: state.locale,
                    en: "Composable onboarding · Motion lab · Standalone preview",
                    zhHans: "模块化引导流程 · 动效实验室 · 纯预览演示",
                    zhHant: "模組化引導流程 · 動效實驗室 · 純預覽示範",
                    ja: "モジュール式オンボーディング · モーションラボ · プレビュー",
                    ko: "모듈형 온보딩 · 애니메이션 랩 · 단독 미리보기",
                    de: "Modulares Onboarding · Animations-Labor · Vorschau",
                    fr: "Accueil modulaire · Labo d’animations · Aperçu",
                    es: "Bienvenida modular · Laboratorio · Vista previa"
                )
            )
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
                    isBusy: state.isBusy,
                    onCompleted: {
                        state.statusLog = OnboardStrings.text(
                            locale: state.locale,
                            en: "Inline preview completed",
                            zhHans: "内联预览已完成",
                            zhHant: "內嵌預覽已完成",
                            ja: "インラインプレビューが完了しました",
                            ko: "인라인 미리보기가 완료됨",
                            de: "Inline-Vorschau abgeschlossen",
                            fr: "Aperçu intégré terminé",
                            es: "Vista previa integrada completada"
                        )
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
                    Text("\(OnboardStrings.text(locale: state.locale, en: "Intro", zhHans: "开场", zhHant: "開場", ja: "イントロ", ko: "인트로", de: "Intro", fr: "Intro", es: "Inicio")): \(introStyleLabel(state.introStyle))")
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("\(OnboardStrings.text(locale: state.locale, en: "Complete", zhHans: "完成", zhHant: "完成", ja: "完了", ko: "완료", de: "Abschluss", fr: "Fin", es: "Final")): \(celebrationStyleLabel(state.celebrationStyle))")
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("\(String(format: "%.1f", state.animationSpeed))×")
                }
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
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
