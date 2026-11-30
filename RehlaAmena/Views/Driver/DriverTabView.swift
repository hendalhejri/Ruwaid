import SwiftUI

// الشريط السفلي للسائق (نفس شكل ولي الأمر)
struct DriverTabView: View {
    let onLogout: () -> Void
    @StateObject private var session: DriverSessionViewModel   // مصدر بيانات السائق المشترك لكل التبويبات

    // رمز السائق يجي من شاشة الدخول، فننشئ الـ ViewModel هنا
    init(driverId: String, onLogout: @escaping () -> Void) {
        self.onLogout = onLogout
        _session = StateObject(wrappedValue: DriverSessionViewModel(driverId: driverId))
    }

    var body: some View {
        TabView {
            Tab("الرئيسية", systemImage: "house.fill") {
                NavigationStack { DriverHomeView() }
            }
            Tab("طلاب حافلتي", systemImage: "person.3.fill") {
                NavigationStack { DriverStudentsView() }
            }
            Tab("التنبيهات", systemImage: "bell.fill") {
                NavigationStack { DriverAlertsView() }
            }
            .badge(session.urgentAlertsCount)                  // عدد تنبيهات "طفل داخل الحافلة"
            Tab("الإعدادات", systemImage: "gearshape") {
                NavigationStack { DriverSettingsView(onLogout: onLogout) }
            }
        }
        .tint(.brandPrimary)
        .environmentObject(session)
        .task { await session.start() }                        // بعد الدخول: الإذن ثم التحميل ثم الفحص الدوري
        .fullScreenCover(item: $session.activeUrgentAlert) { alert in
            ChildLeftOnBusAlertView(alert: alert,                              // الشاشة الحمراء
                                    verificationMessage: session.verificationMessage,
                                    isVerifying: session.isVerifying,
                                    onVerify: session.verifyBusChecked)                                                                               // fullScreenCover ما تنقفل بالسحب — بس بالزر
        }
    }
}
