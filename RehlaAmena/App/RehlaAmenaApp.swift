import SwiftUI                                         // إطار بناء الواجهات

// نقطة بداية التطبيق: أول شي يشتغل لما ينفتح التطبيق
@main
struct RehlaAmenaApp: App {
    @StateObject private var root = RootViewModel()   // حالة الدخول والتبويب الحالي: تعيش طول عمر التطبيق، فتغيير اللغة ما يطلّع المستخدم

    init() {
        NotificationPresentationDelegate.shared.install()   // التنبيه يطلع كبانر حتى والتطبيق مفتوح (willPresent)
    }

    var body: some Scene {
        WindowGroup {                                  // نافذة التطبيق الرئيسية
            RootView(viewModel: root)                  // الشاشة الجذرية: تطبّق اللغة وتقرر وش يظهر (الترحيب أو حساب ولي الأمر أو المدرسة)
        }
    }
}
