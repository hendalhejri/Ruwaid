import SwiftUI

// تنبيهات المدرسة
struct SchoolAlertsView: View {
    @EnvironmentObject private var schoolAlerts: SchoolAlertsViewModel   // "طفل داخل الحافلة" اليوم بأسماء حقيقية

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("نخبرك فقط عند الحاجة، ونوضح لك ما قمنا به")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                if schoolAlerts.alerts.isEmpty {
                    Label("كل الباصات بخير", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.safe)
                        .cardStyle()
                }
                ForEach(schoolAlerts.alerts) { AlertCard(alert: $0) }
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
