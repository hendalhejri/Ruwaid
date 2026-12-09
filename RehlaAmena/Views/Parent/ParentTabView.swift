import SwiftUI

// الشريط السفلي لولي الأمر
struct ParentTabView: View {
    @Binding var selectedTab: Int                              // التبويب الحالي (محفوظ في RootViewModel)
    let onLogout: () -> Void
    @StateObject private var session = LiveTripViewModel()     // مصدر الرحلة المشترك لكل التبويبات
    @StateObject private var tripNotifications = NotificationsViewModel()   // تنبيهات أحداث الرحلة (تعيش طول ما ولي الأمر داخل)
    @StateObject private var family = FamilyViewModel()                     // أطفال ولي الأمر الحقيقيين لكل الشاشات

    var body: some View {
        TabView(selection: $selectedTab) {                     // يبقى على نفس التبويب بعد تغيير اللغة
            Tab("الرئيسية", systemImage: "house.fill", value: 0) {
                NavigationStack { HomeView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("الخريطة", systemImage: "map.fill", value: 1) {
                NavigationStack { MapScreen().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("السجل", systemImage: "clock", value: 2) {
                NavigationStack { HistoryView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("الإعدادات", systemImage: "gearshape", value: 3) {
                NavigationStack { SettingsView(onLogout: onLogout).toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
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
