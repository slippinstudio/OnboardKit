import Foundation

/// Concrete languages built into OnboardKit chrome UI.
public enum OnboardLanguage: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja
    case ko
    case de
    case fr
    case es

    public var id: String { rawValue }

    public var locale: OnboardLocale {
        switch self {
        case .en: .en
        case .zhHans: .zhHans
        case .zhHant: .zhHant
        case .ja: .ja
        case .ko: .ko
        case .de: .de
        case .fr: .fr
        case .es: .es
        }
    }
}

/// Built-in chrome locale selector aligned with `GrantKit.GrantLocale`.
public enum OnboardLocale: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja
    case ko
    case de
    case fr
    case es

    public var id: String { rawValue }

    public var resolvedLanguage: OnboardLanguage {
        switch self {
        case .system:
            return Self.resolveLanguage()
        case .en:
            return .en
        case .zhHans:
            return .zhHans
        case .zhHant:
            return .zhHant
        case .ja:
            return .ja
        case .ko:
            return .ko
        case .de:
            return .de
        case .fr:
            return .fr
        case .es:
            return .es
        }
    }

    public static func resolveLanguage(
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> OnboardLanguage {
        for raw in preferredLanguages {
            let tag = raw.lowercased().replacingOccurrences(of: "_", with: "-")
            if tag.hasPrefix("zh-hant") || tag.hasPrefix("zh-tw") || tag.hasPrefix("zh-hk") || tag.hasPrefix("zh-mo") {
                return .zhHant
            }
            if tag.hasPrefix("zh-hans") || tag.hasPrefix("zh-cn") || tag.hasPrefix("zh-sg") || tag == "zh" || tag.hasPrefix("zh-") {
                return .zhHans
            }
            if tag == "ja" || tag.hasPrefix("ja-") {
                return .ja
            }
            if tag == "ko" || tag.hasPrefix("ko-") {
                return .ko
            }
            if tag == "de" || tag.hasPrefix("de-") {
                return .de
            }
            if tag == "fr" || tag.hasPrefix("fr-") {
                return .fr
            }
            if tag == "es" || tag.hasPrefix("es-") {
                return .es
            }
            if tag == "en" || tag.hasPrefix("en-") {
                return .en
            }
        }
        return .en
    }

    public var displayName: String {
        switch self {
        case .system: "System"
        case .en: "English"
        case .zhHans: "简体中文"
        case .zhHant: "繁體中文"
        case .ja: "日本語"
        case .ko: "한국어"
        case .de: "Deutsch"
        case .fr: "Français"
        case .es: "Español"
        }
    }

    public func displayName(in locale: OnboardLocale) -> String {
        if self == .system {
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
        }
        return displayName
    }
}

/// Customizable navigation and badge strings so host apps can override any built-in chrome copy.
public struct OnboardChromeCopy: Sendable {
    public var back: String
    public var next: String
    public var start: String
    public var finish: String
    public var grant: String
    public var granted: String
    public var pendingApproval: String
    public var denied: String
    public var checking: String
    public var unavailable: String
    public var requiredBadge: String
    public var optionalBadge: String
    public var restart: String
    public var stepCounterFormat: @Sendable (_ current: Int, _ total: Int) -> String

    public init(
        back: String,
        next: String,
        start: String,
        finish: String,
        grant: String,
        granted: String,
        pendingApproval: String,
        denied: String,
        checking: String,
        unavailable: String,
        requiredBadge: String,
        optionalBadge: String,
        restart: String = "Restart",
        stepCounterFormat: @escaping @Sendable (_ current: Int, _ total: Int) -> String
    ) {
        self.back = back
        self.next = next
        self.start = start
        self.finish = finish
        self.grant = grant
        self.granted = granted
        self.pendingApproval = pendingApproval
        self.denied = denied
        self.checking = checking
        self.unavailable = unavailable
        self.requiredBadge = requiredBadge
        self.optionalBadge = optionalBadge
        self.restart = restart
        self.stepCounterFormat = stepCounterFormat
    }

    public func stepCounter(current: Int, total: Int) -> String {
        stepCounterFormat(current, total)
    }

    public static func resolved(for locale: OnboardLocale, override: OnboardChromeCopy? = nil) -> OnboardChromeCopy {
        if let override {
            return override
        }
        return OnboardChromeCopy(
            back: OnboardStrings.text(
                locale: locale,
                en: "Back",
                zhHans: "上一步",
                zhHant: "上一步",
                ja: "戻る",
                ko: "뒤로",
                de: "Zurück",
                fr: "Retour",
                es: "Atrás"
            ),
            next: OnboardStrings.text(
                locale: locale,
                en: "Next",
                zhHans: "下一步",
                zhHant: "下一步",
                ja: "次へ",
                ko: "다음",
                de: "Weiter",
                fr: "Suivant",
                es: "Siguiente"
            ),
            start: OnboardStrings.text(
                locale: locale,
                en: "Get Started",
                zhHans: "开始设置",
                zhHant: "開始設定",
                ja: "始める",
                ko: "시작하기",
                de: "Los geht’s",
                fr: "Commencer",
                es: "Empezar"
            ),
            finish: OnboardStrings.text(
                locale: locale,
                en: "Start Using",
                zhHans: "开始使用",
                zhHant: "開始使用",
                ja: "使い始める",
                ko: "사용 시작",
                de: "Fertig",
                fr: "Terminer",
                es: "Finalizar"
            ),
            grant: OnboardStrings.text(
                locale: locale,
                en: "Grant",
                zhHans: "去授权",
                zhHant: "去授權",
                ja: "許可",
                ko: "허용",
                de: "Erlauben",
                fr: "Autoriser",
                es: "Permitir"
            ),
            granted: OnboardStrings.text(
                locale: locale,
                en: "Granted",
                zhHans: "已授权",
                zhHant: "已授權",
                ja: "許可済み",
                ko: "허용됨",
                de: "Erlaubt",
                fr: "Autorisé",
                es: "Permitido"
            ),
            pendingApproval: OnboardStrings.text(
                locale: locale,
                en: "Pending Approval",
                zhHans: "待批准",
                zhHant: "待核准",
                ja: "承認待ち",
                ko: "승인 대기 중",
                de: "Ausstehend",
                fr: "En attente",
                es: "Pendiente"
            ),
            denied: OnboardStrings.text(
                locale: locale,
                en: "Denied",
                zhHans: "未允许",
                zhHant: "未允許",
                ja: "拒否",
                ko: "거부됨",
                de: "Verweigert",
                fr: "Refusé",
                es: "Denegado"
            ),
            checking: OnboardStrings.text(
                locale: locale,
                en: "Checking",
                zhHans: "检测中",
                zhHant: "檢查中",
                ja: "確認中",
                ko: "확인 중",
                de: "Prüfen",
                fr: "Vérification",
                es: "Comprobando"
            ),
            unavailable: OnboardStrings.text(
                locale: locale,
                en: "Unavailable",
                zhHans: "不可用",
                zhHant: "無法使用",
                ja: "利用不可",
                ko: "사용 불가",
                de: "Nicht verfügbar",
                fr: "Indisponible",
                es: "No disponible"
            ),
            requiredBadge: OnboardStrings.text(
                locale: locale,
                en: "Required",
                zhHans: "必需",
                zhHant: "必需",
                ja: "必須",
                ko: "필수",
                de: "Erforderlich",
                fr: "Requis",
                es: "Obligatorio"
            ),
            optionalBadge: OnboardStrings.text(
                locale: locale,
                en: "Optional",
                zhHans: "可选",
                zhHant: "選用",
                ja: "任意",
                ko: "선택",
                de: "Optional",
                fr: "Facultatif",
                es: "Opcional"
            ),
            restart: OnboardStrings.text(
                locale: locale,
                en: "Restart",
                zhHans: "重来",
                zhHant: "重來",
                ja: "やり直す",
                ko: "다시 시작",
                de: "Neu starten",
                fr: "Recommencer",
                es: "Reiniciar"
            ),
            stepCounterFormat: { current, total in
                OnboardStrings.text(
                    locale: locale,
                    en: "Step \(current) of \(total)",
                    zhHans: "第 \(current) / \(total) 步",
                    zhHant: "第 \(current) / \(total) 步",
                    ja: "ステップ \(current) / \(total)",
                    ko: "\(total)단계 중 \(current)단계",
                    de: "Schritt \(current) von \(total)",
                    fr: "Étape \(current) sur \(total)",
                    es: "Paso \(current) de \(total)"
                )
            }
        )
    }
}

/// Built-in 8-language localization helper.
public enum OnboardStrings {
    public static func text(
        locale: OnboardLocale,
        en: String,
        zhHans: String,
        zhHant: String,
        ja: String,
        ko: String,
        de: String,
        fr: String,
        es: String
    ) -> String {
        switch locale.resolvedLanguage {
        case .en: en
        case .zhHans: zhHans
        case .zhHant: zhHant
        case .ja: ja
        case .ko: ko
        case .de: de
        case .fr: fr
        case .es: es
        }
    }
}
