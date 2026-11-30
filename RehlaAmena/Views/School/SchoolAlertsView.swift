import SwiftUI

// تنبيهات المدرسة: اللي نزلوا وما دخلوا للحين، والتصعيد والمهل والقراءات غير المتوقعة
struct SchoolAlertsView: View {
    @EnvironmentObject private var dashboard: SchoolDashboardViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("نخبرك فقط عند الحاجة، ونوضح لك ما قمنا به")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                if !dashboard.offBusStudents.isEmpty {
                    SectionTitle(text: "نزلوا من الباص ولم يدخلوا المدرسة بعد")
                    ForEach(dashboard.offBusStudents) { StudentRow(student: $0) }
                }
                if dashboard.alerts.isEmpty {
                    Label("كل الباصات بخير", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.safe)
                        .cardStyle()
                } else {
                    SectionTitle(text: "تنبيهات اليوم")
                    ForEach(dashboard.alerts) { AlertCard(alert: $0) }
                }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("التنبيهات")
    }
}

#Preview {
    NavigationStack { SchoolAlertsView() }.previewEnvironment()
}
