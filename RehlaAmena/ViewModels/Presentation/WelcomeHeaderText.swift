import Foundation                                      // L10n

// نصوص رأس شاشة الترحيب حسب اللغة — الثوابت العربية في Config.Welcome، والترجمة من الكتالوج
enum WelcomeHeaderText {
    static var appName: String { L10n.tr(key: Config.Welcome.appName) }     // "رويد" / "Ruwaid"
    static var subtitle: String { L10n.tr(key: Config.Welcome.subtitle) }   // "رحلة آمنة من الباب إلى الباب" / "A safe journey, from door to door"
}
