import SwiftUI

// لوحة المدرسة (التبويبات) — بيانات حقيقية: كل الطلاب ومكانهم، والتنبيهات
struct SchoolHomeView: View {
    let onLogout: () -> Void
    @StateObject private var dashboard = SchoolDashboardViewModel()   // مصدر لوحة المدرسة لكل التبويبات

    var body: some View {
        TabView {
            Tab("الباصات", systemImage: "bus.fill") {
                NavigationStack { SchoolBusesView() }
            }
            Tab("التنبيهات", systemImage: "bell.fill") {
                NavigationStack { SchoolAlertsView() }
            }
            .badge(dashboard.alerts.count)                     // عدد تنبيهات اليوم
            Tab("الطلاب", systemImage: "person.3.fill") {
                NavigationStack { SchoolStudentsView() }
            }
            Tab("الإعدادات", systemImage: "gearshape") {
                NavigationStack { SchoolSettingsView(onLogout: onLogout) }
            }
        }
        .tint(.brandPrimary)
        .environmentObject(dashboard)
        .task { await dashboard.start() }                      // كل ٣ ثواني: الطلاب والمرور والتنبيهات
    }
}

#Preview {
    SchoolHomeView(onLogout: {}).previewEnvironment()
}
