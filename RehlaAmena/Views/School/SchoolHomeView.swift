import SwiftUI

// لوحة المدرسة (التبويبات) — بيانات حقيقية: كل الطلاب ومكانهم، والتنبيهات
struct SchoolHomeView: View {
    @Binding var selectedTab: Int                              // التبويب الحالي (محفوظ في RootViewModel)
    let onLogout: () -> Void
    @StateObject private var dashboard = SchoolDashboardViewModel()   // مصدر لوحة المدرسة لكل التبويبات

    var body: some View {
        TabView(selection: $selectedTab) {                     // يبقى على نفس التبويب بعد تغيير اللغة
            Tab("الباصات", systemImage: "bus.fill", value: 0) {
                NavigationStack { SchoolBusesView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("التنبيهات", systemImage: "bell.fill", value: 1) {
                NavigationStack { SchoolAlertsView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            .badge(dashboard.alerts.count)                     // عدد تنبيهات اليوم
            Tab("الطلاب", systemImage: "person.3.fill", value: 2) {
                NavigationStack { SchoolStudentsView().toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
            Tab("الإعدادات", systemImage: "gearshape", value: 3) {
                NavigationStack { SchoolSettingsView(onLogout: onLogout).toolbarRole(.editor) }   // زر الرجوع سهم بس: كلمة iOS (Back) كانت تطلع بلغة الجوال مو لغة التطبيق
            }
        }
        .tint(.brandPrimary)
        .environmentObject(dashboard)
        .task { await dashboard.start() }                      // كل ٣ ثواني: الطلاب والمرور والتنبيهات
    }
}

#Preview {
    SchoolHomeView(selectedTab: .constant(0), onLogout: {}).previewEnvironment()
}
