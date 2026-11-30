import SwiftUI

// لوحة المدرسة (التبويبات)
struct SchoolHomeView: View {
    let onLogout: () -> Void
    @StateObject private var session = LiveTripViewModel()     // مصدر الرحلة المشترك لتبويبات المدرسة

    var body: some View {
        TabView {
            Tab("الباصات", systemImage: "bus.fill") {
                NavigationStack { SchoolBusesView() }
            }
            Tab("التنبيهات", systemImage: "bell.fill") {
                NavigationStack { SchoolAlertsView() }
            }
            .badge(session.schoolAlerts.count)                 // عدد التنبيهات على التبويب
            Tab("الطلاب", systemImage: "person.3.fill") {
                NavigationStack { SchoolStudentsView() }
            }
            Tab("الإعدادات", systemImage: "gearshape") {
                NavigationStack { SchoolSettingsView(onLogout: onLogout) }
            }
        }
        .tint(.brandPrimary)
        .environmentObject(session)
        .task { await session.startPolling() }
    }
}

#Preview {
    SchoolHomeView(onLogout: {}).previewEnvironment()
}
