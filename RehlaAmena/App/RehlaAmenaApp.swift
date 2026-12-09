import SwiftUI                                         // إطار بناء الواجهات

// نقطة بداية التطبيق: أول شي يشتغل لما ينفتح التطبيق
@main
struct RehlaAmenaApp: App {
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = AppLanguage.defaultLanguage   // اللغة المختارة (عربي افتراضيًا)

    init() {
        NotificationPresentationDelegate.shared.install()   // التنبيه يطلع كبانر حتى والتطبيق مفتوح (willPresent)
    }

    var body: some Scene {
        WindowGroup {                                  // نافذة التطبيق الرئيسية
            RootView()                                 // الشاشة الجذرية تقرر وش يظهر (الترحيب أو حساب ولي الأمر أو المدرسة)
                .environment(\.layoutDirection, language.layoutDirection)   // العربي من اليمين لليسار، والإنجليزي من اليسار لليمين
                .environment(\.locale, language.locale)                     // ترجمة Text والتواريخ والأرقام حسب اللغة
        }
    }
}
