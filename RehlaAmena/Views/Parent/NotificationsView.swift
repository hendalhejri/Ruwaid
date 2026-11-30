import SwiftUI

// التنبيهات
struct NotificationsView: View {
    @EnvironmentObject private var session: LiveTripViewModel     // تنبيهات الحساسات
    @EnvironmentObject private var family: FamilyViewModel        // أحداث الأطفال الحقيقية
    @StateObject private var viewModel = NotificationsListViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker("النوع", selection: $viewModel.showsAttentionOnly) {
                    Text("الكل").tag(false)
                    Text("يحتاج انتباهك").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.bottom, 8)
                if viewModel.showsAttentionOnly {
                    AttentionOnlySection(alerts: session.parentAlerts, leaderCallURL: family.leaderCallURL)
                } else {
                    AllNotificationsSection(todayAlerts: session.todayAlerts,
                                            todayEvents: family.todayEvents,
                                            yesterdayEvents: family.yesterdayEvents,
                                            leaderCallURL: family.leaderCallURL)
                }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("التنبيهات")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// "يحتاج انتباهك" فقط
private struct AttentionOnlySection: View {
    let alerts: [AttentionAlert]
    let leaderCallURL: URL                                        // اتصال بقائد المركبة الحقيقي

    var body: some View {
        Text("نخبرك فقط عند الحاجة، ونوضح لك ما قمنا به")
            .font(.footnote)
            .foregroundStyle(Color.textSecondary)
        if alerts.isEmpty {
            Label("كل شيء على ما يرام", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.safe)
                .cardStyle()
        }
        ForEach(alerts) { AlertCard(alert: $0, leaderCallURL: leaderCallURL) }
    }
}

// "الكل": اليوم ثم أمس
private struct AllNotificationsSection: View {
    let todayAlerts: [AttentionAlert]
    let todayEvents: [TripEvent]
    let yesterdayEvents: [TripEvent]
    let leaderCallURL: URL

    var body: some View {
        SectionTitle(text: "اليوم")
        ForEach(todayAlerts) { AlertCard(alert: $0, leaderCallURL: leaderCallURL) }
        ForEach(todayEvents) { EventRow(event: $0) }
        SectionTitle(text: "أمس")
        ForEach(yesterdayEvents) { EventRow(event: $0) }
    }
}

#Preview {
    NavigationStack { NotificationsView() }.previewEnvironment()
}
