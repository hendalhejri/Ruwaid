import SwiftUI                                         // LayoutDirection (والباقي من Foundation)

// لغة التطبيق: العربي (الافتراضي) أو الإنجليزي — محفوظة في UserDefaults بمفتاح appLanguage
// الواجهة تقراها بـ @AppStorage، والـ ViewModels والخدمات تقراها من AppLanguage.current وقت بناء النص
enum AppLanguage: String, CaseIterable, Identifiable {
    case ar                                            // العربي — لغة المصدر في Localizable.xcstrings
    case en                                            // الإنجليزي

    static let storageKey = "appLanguage"              // نفس مفتاح @AppStorage("appLanguage")
    static let defaultLanguage: AppLanguage = .ar      // أول تشغيل = عربي

    var id: String { rawValue }                        // للـ ForEach في الـ Picker

    // اللغة المختارة الحين (قيمة غريبة أو ما فيه قيمة = عربي)
    static var current: AppLanguage {
        from(storedValue: UserDefaults.standard.string(forKey: storageKey))   // القيمة المحفوظة → اللغة
    }

    // القيمة المحفوظة → اللغة: ما فيه قيمة أو قيمة غريبة = عربي (منفصلة عشان تنختبر بدون حالة المحاكي)
    static func from(storedValue: String?) -> AppLanguage {
        storedValue.flatMap(AppLanguage.init(rawValue:)) ?? defaultLanguage
    }

    // locale الواجهة والتنسيق: العربي بأرقام عربية (نفس القديم بالضبط)، والإنجليزي بأرقام إنجليزية
    var locale: Locale {
        switch self {
        case .ar: Locale(identifier: "ar_SA@numbers=arab")   // ١٢٣ والتواريخ بالعربي
        case .en: Locale(identifier: "en_US")                 // 123 والتواريخ بالإنجليزي
        }
    }

    // اتجاه الواجهة: العربي من اليمين، والإنجليزي من اليسار
    var layoutDirection: LayoutDirection {
        switch self {
        case .ar: .rightToLeft                         // نفس القديم
        case .en: .leftToRight                         // الإنجليزي
        }
    }

    // اسم اللغة بلغتها نفسها — ما يترجم، عشان المستخدم يعرف لغته حتى لو الواجهة بغيرها
    var nativeName: String {
        switch self {
        case .ar: "العربية"
        case .en: "English"
        }
    }
}

// نص مترجم من Localizable.xcstrings باللغة المختارة — للنصوص اللي تنبني كـ String
// (ViewModels والخدمات والإشعارات والأخطاء)، لأن Text("...") بس هو اللي يترجم تلقائيًا
enum L10n {
    // تنسيق الأرقام داخل النص (مثل \(count)) يبقى أرقام إنجليزية زي ما كان قبل الترجمة بالضبط
    // الأرقام العربية تجي من .arabic بس، وهي تتبع اللغة
    private static let interpolationLocale = Locale(identifier: "en_US_POSIX")

    // Foundation يحيط القيم المدمجة بعلامات اتجاه مخفية (U+2068 / U+2069) — نشيلها عشان النص يطلع نفس القديم حرفيًا
    private static let isolationMarks: Set<Character> = ["\u{2068}", "\u{2069}"]

    // ملف اللغة المختارة (ar.lproj أو en.lproj) — مو لغة الجهاز
    private static var languageBundle: Bundle {
        Bundle.main.url(forResource: AppLanguage.current.rawValue, withExtension: "lproj")
            .flatMap(Bundle.init(url:)) ?? .main
    }

    // نص حرفي من الكود: L10n.tr("ركب \(name) الباص") — المترجم يلقاه تلقائيًا لأنه LocalizedStringResource
    static func tr(_ resource: LocalizedStringResource) -> String {
        let text = String(localized: resource.defaultValue, table: resource.table,
                          bundle: languageBundle, locale: interpolationLocale)   // بدون ترجمة = العربي كما هو
        return String(text.filter { !isolationMarks.contains($0) })              // نفس النص القديم بدون العلامات المخفية
    }

    // الدالة الوحيدة لعرض اسم أو لوحة من Firebase: الإنجليزي لما اللغة en وفيه قيمة، وإلا العربي كما هو
    static func display(arabic: String, english: String?) -> String {
        guard AppLanguage.current == .en,                                   // الواجهة إنجليزي
              let english, !english.trimmingCharacters(in: .whitespaces).isEmpty else { return arabic }   // الحقل فاضي = العربي
        return english                                                      // nameEn / plateEn
    }

    // نص من ثابت (مثل Config.Notifications.title) — المفتاح هو النص العربي نفسه
    static func tr(key: String) -> String {
        String(localized: String.LocalizationValue(key), bundle: languageBundle, locale: interpolationLocale)
    }
}
