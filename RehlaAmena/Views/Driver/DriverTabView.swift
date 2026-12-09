import SwiftUI

// الشريط السفلي للسائق (نفس شكل ولي الأمر)
struct DriverTabView: View {
    @Binding var selectedTab: Int                              // التبويب الحالي (محفوظ في RootViewModel)
    let onLogout: () -> Void
    @StateObject private var session: DriverSessionViewModel   // مصدر بيانات السائق المشترك لكل التبويبات

    // رمز السائق يجي من شاشة الدخول، فننشئ الـ ViewModel هنا
    init(driverId: String, selectedTab: Binding<Int>, onLogout: @escaping () -> Void) {
        _selectedTab = selectedTab                             // التبويب من فوق
        self.onLogout = onLogout
        _session = StateObject(wrappedValue: DriverSessionViewModel(driverId: driverId))
    }

    var body: some View {
        TabView(selection: $selectedTab) {                     // يبقى على نفس التبويب بعد تغيير اللغة
            Tab("الرئيسية", systemImage: "house.fill", value: 0) {
                NavigationStack { DriverHomeView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("طلاب حافلتي", systemImage: "person.3.fill", value: 1) {
                NavigationStack { DriverStudentsView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("التنبيهات", systemImage: "bell.fill", value: 2) {
                NavigationStack { DriverAlertsView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            .badge(session.urgentAlertsCount)                  // عدد تنبيهات "طفل داخل الحافلة"
            Tab("الإعدادات", systemImage: "gearshape", value: 3) {
                NavigationStack { DriverSettingsView(onLogout: onLogout).toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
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
