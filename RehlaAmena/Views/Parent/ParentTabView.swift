import SwiftUI

// الشريط السفلي لولي الأمر
struct ParentTabView: View {
    let onLogout: () -> Void
    @StateObject private var session = LiveTripViewModel()     // مصدر الرحلة المشترك لكل التبويبات
    @StateObject private var tripNotifications = NotificationsViewModel()   // تنبيهات أحداث الرحلة (تعيش طول ما ولي الأمر داخل)
    @StateObject private var family = FamilyViewModel()                     // أطفال ولي الأمر الحقيقيين لكل الشاشات

    var body: some View {
        TabView {
            Tab("الرئيسية", systemImage: "house.fill") {
                NavigationStack { HomeView() }
            }
            Tab("الخريطة", systemImage: "map.fill") {
                NavigationStack { MapScreen() }
            }
            Tab("السجل", systemImage: "clock") {
                NavigationStack { HistoryView() }
            }
            Tab("الإعدادات", systemImage: "gearshape") {
                NavigationStack { SettingsView(onLogout: onLogout) }
            }
        }
        .tint(.brandPrimary)
        .environmentObject(session)                            // كل الشاشات تحت تقدر تقراه
        .environmentObject(family)                             // بيانات الأطفال الحقيقية
        .task { await session.startPolling() }                 // يبدأ القراءة ويتوقف تلقائيًا لما تختفي الشاشة
        .task { await tripNotifications.start() }              // هنا = بعد تسجيل الدخول: نطلب الإذن ثم نتابع /events
        .task { await family.start() }                         // الأطفال وحالتهم وأحداثهم كل ٣ ثواني
    }
}
