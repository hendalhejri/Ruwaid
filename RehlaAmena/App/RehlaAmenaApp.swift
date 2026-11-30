import SwiftUI                                         // إطار بناء الواجهات

// نقطة بداية التطبيق: أول شي يشتغل لما ينفتح التطبيق
@main
struct RehlaAmenaApp: App {
    init() {
        NotificationPresentationDelegate.shared.install()   // التنبيه يطلع كبانر حتى والتطبيق مفتوح (willPresent)
    }

    var body: some Scene {
        WindowGroup {                                  // نافذة التطبيق الرئيسية
            RootView()                                 // الشاشة الجذرية تقرر وش يظهر (الترحيب أو حساب ولي الأمر أو المدرسة)
                .environment(\.layoutDirection, .rightToLeft)   // التطبيق كامل من اليمين لليسار
                .environment(\.locale, .arabic)                 // التواريخ والأرقام بالعربي
        }
    }
}
