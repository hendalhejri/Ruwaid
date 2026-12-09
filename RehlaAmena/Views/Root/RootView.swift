import SwiftUI

// يحدد أي شاشة تظهر: الترحيب أو حساب ولي الأمر أو المدرسة
struct RootView: View {
    @StateObject private var viewModel = RootViewModel()   // الشاشة تملك الـ ViewModel طول ما هي موجودة
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = AppLanguage.defaultLanguage   // اللغة المختارة

    var body: some View {
        Group {                                        // الشاشات كلها تحت مجموعة وحدة
        switch viewModel.loggedInRole {
        case .parent:
            ParentTabView(onLogout: viewModel.logOut)
        case .school:
            SchoolHomeView(onLogout: viewModel.logOut)
        case .driver:
            if let driverId = viewModel.driverId {
                DriverTabView(driverId: driverId, onLogout: viewModel.logOut)
            }
        case nil:
            WelcomeView(onLogin: viewModel.logIn(as:), onDriverLogin: viewModel.logInAsDriver(driverId:))
        }
        }
        .id(language)                                  // تغيير اللغة يعيد بناء الشاشات فتتحدّث كل النصوص فورًا — وتسجيل الدخول يبقى (viewModel فوق)
    }
}
