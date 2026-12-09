import Combine                                         // ObservableObject و @Published

// يحدد أي حساب داخل الحين (أو ما أحد داخل)
@MainActor
final class RootViewModel: ObservableObject {
    @Published private(set) var loggedInRole: UserRole?    // nil = شاشة الترحيب
    @Published private(set) var driverId: String?          // رمز السائق لما يكون الدور سائق
    @Published var selectedTab = 0                         // التبويب الحالي — هنا عشان يبقى بعد تغيير اللغة (إعادة بناء الشاشات)

    func logIn(as role: UserRole) {                        // ولي الأمر والمدرسة
        selectedTab = 0                                    // كل دخول يبدأ من التبويب الأول
        loggedInRole = role
    }

    // السائق: نحفظ رمزه عشان مساره يحمّل بياناته وحافلته
    func logInAsDriver(driverId: String) {
        self.driverId = driverId
        selectedTab = 0                                    // كل دخول يبدأ من التبويب الأول
        loggedInRole = .driver
    }

    // تسجيل الخروج يرجع للترحيب
    func logOut() {
        #if DEBUG                                      // أدوات العرض بس
        TripReplayViewModel.shared.stop()              // نوقف إعادة الرحلة لو كانت شغالة في الخلفية
        #endif
        loggedInRole = nil
        driverId = nil
        selectedTab = 0                                    // الدخول الجاي يبدأ من الأول
    }
}
