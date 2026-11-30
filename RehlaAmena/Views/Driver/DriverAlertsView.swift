import SwiftUI

// سجل تنبيهات السائق: الغياب + طفل داخل الحافلة
struct DriverAlertsView: View {
    @EnvironmentObject private var session: DriverSessionViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("بلاغات الغياب، والطفل المنسي، والقراءات غير المتوقعة عند نقاط التفتيش")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                if let message = session.unassignedMessage, !session.isLoading {
                    InfoNoticeCard(message: message)                   // ما له حافلة = ما له تنبيهات
                } else if session.alerts.isEmpty {
                    Label("لا توجد تنبيهات", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.safe)
                        .cardStyle()
                }
                ForEach(session.alerts) { EventRow(event: $0.asTripEvent) }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("التنبيهات")
    }
}

#Preview {
    NavigationStack { DriverAlertsView() }
        .environmentObject(DriverSessionViewModel(driverId: "preview"))
        .previewEnvironment()
}
