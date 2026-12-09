import SwiftUI

// يحدد أي شاشة تظهر: الترحيب أو حساب ولي الأمر أو المدرسة
struct RootView: View {
    @ObservedObject var viewModel: RootViewModel        // يملكه RehlaAmenaApp — ما ينعاد إنشاؤه مع تغيير اللغة
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = AppLanguage.defaultLanguage   // اللغة المختارة

    var body: some View {
        Group {                                        // الشاشات كلها تحت مجموعة وحدة
        switch viewModel.loggedInRole {
        case .parent:
            ParentTabView(selectedTab: $viewModel.selectedTab, onLogout: viewModel.logOut)   // التبويب الحالي من فوق
        case .school:
            SchoolHomeView(selectedTab: $viewModel.selectedTab, onLogout: viewModel.logOut)
        case .driver:
            if let driverId = viewModel.driverId {
                DriverTabView(driverId: driverId, selectedTab: $viewModel.selectedTab, onLogout: viewModel.logOut)
            }
        case nil:
            WelcomeView(onLogin: viewModel.logIn(as:), onDriverLogin: viewModel.logInAsDriver(driverId:))
        }
        }
        .id(language)                                  // تغيير اللغة يعيد بناء الشاشات كلها فتتحدّث كل النصوص فورًا — والدخول والتبويب يبقون (viewModel فوق)
        .environment(\.layoutDirection, language.layoutDirection)   // هنا مو في App: الـ View يعيد الرسم أكيد لما تتغير اللغة (App ما كان يعيد)
        .environment(\.locale, language.locale)                     // ترجمة Text والتواريخ والأرقام حسب اللغة
    }
}
