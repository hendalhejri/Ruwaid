import SwiftUI

// تنبيهات المدرسة
struct SchoolAlertsView: View {
    @EnvironmentObject private var session: LiveTripViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("نخبرك فقط عند الحاجة، ونوضح لك ما قمنا به")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                if session.schoolAlerts.isEmpty {
                    Label("كل الباصات بخير", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.safe)
                        .cardStyle()
                }
                ForEach(session.schoolAlerts) { AlertCard(alert: $0) }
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
