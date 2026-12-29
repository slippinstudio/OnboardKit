import Foundation

/// Built-in chrome locale selector aligned with `GrantKit.GrantLocale`.
public enum OnboardLocale: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"

    public var id: String { rawValue }

    public var isSimplifiedChinese: Bool {
        switch self {
        case .zhHans:
            return true
        case .en:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.hasPrefix("zh-Hans") || preferred == "zh" || preferred.hasPrefix("zh-CN")
        }
    }
}

/// Customizable navigation and badge strings so host apps with 3–8+ languages
/// can supply their own localized chrome copy instead of relying solely on built-in zh/en.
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
            back: OnboardStrings.text(locale: locale, zh: "上一步", en: "Back"),
            next: OnboardStrings.text(locale: locale, zh: "下一步", en: "Next"),
            start: OnboardStrings.text(locale: locale, zh: "开始设置", en: "Get Started"),
            finish: OnboardStrings.text(locale: locale, zh: "开始使用", en: "Start Using"),
            grant: OnboardStrings.text(locale: locale, zh: "去授权", en: "Grant"),
            granted: OnboardStrings.text(locale: locale, zh: "已授权", en: "Granted"),
            pendingApproval: OnboardStrings.text(locale: locale, zh: "待批准", en: "Pending Approval"),
            denied: OnboardStrings.text(locale: locale, zh: "未允许", en: "Denied"),
            checking: OnboardStrings.text(locale: locale, zh: "检测中", en: "Checking"),
            unavailable: OnboardStrings.text(locale: locale, zh: "不可用", en: "Unavailable"),
            requiredBadge: OnboardStrings.text(locale: locale, zh: "必需", en: "Required"),
            optionalBadge: OnboardStrings.text(locale: locale, zh: "可选", en: "Optional"),
            restart: OnboardStrings.text(locale: locale, zh: "重来", en: "Restart"),
            stepCounterFormat: { current, total in
                OnboardStrings.text(
                    locale: locale,
                    zh: "第 \(current) / \(total) 步",
                    en: "Step \(current) of \(total)"
                )
            }
        )
    }
}

/// Minimal built-in localization helper (Simplified Chinese / English).
public enum OnboardStrings {
    public static func text(locale: OnboardLocale, zh: String, en: String) -> String {
        locale.isSimplifiedChinese ? zh : en
    }
}
