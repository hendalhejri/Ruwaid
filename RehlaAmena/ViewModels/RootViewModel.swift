import Combine                                         // ObservableObject و @Published

// يحدد أي حساب داخل الحين (أو ما أحد داخل)
@MainActor
final class RootViewModel: ObservableObject {
    @Published private(set) var loggedInRole: UserRole?    // nil = شاشة الترحيب
    @Published private(set) var driverId: String?          // رمز السائق لما يكون الدور سائق

    func logIn(as role: UserRole) { loggedInRole = role }  // ولي الأمر والمدرسة

    // السائق: نحفظ رمزه عشان مساره يحمّل بياناته وحافلته
    func logInAsDriver(driverId: String) {
        self.driverId = driverId
        loggedInRole = .driver
    }

    // تسجيل الخروج يرجع للترحيب
    func logOut() {
        #if DEBUG                                      // أدوات العرض بس
        TripReplayViewModel.shared.stop()              // نوقف إعادة الرحلة لو كانت شغالة في الخلفية
        #endif
        loggedInRole = nil
        driverId = nil
    }
}
