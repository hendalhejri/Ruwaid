import SwiftUI

// الرئيسية لولي الأمر
struct HomeView: View {
    @EnvironmentObject private var session: LiveTripViewModel  // حالة الرحلة الحية

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HomeHeader(hasAlerts: session.hasParentAlerts)  // الترحيب والجرس
                NavigationLink {
                    ChildProfileView()
                } label: {
                    ChildStatusCard(child: MockData.child,
                                    statusTitle: session.trip.statusTitle,
                                    statusKind: session.trip.statusKind,
                                    steps: session.tripSteps)
                }
                .buttonStyle(.plain)
                NavigationLink {
                    MapScreen()
                } label: {
                    BusLocationCard()
                }
                .buttonStyle(.plain)
                RecentActivitySection(alert: session.homeAlert, events: session.recentEvents)
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// الترحيب وزر التنبيهات
private struct HomeHeader: View {
    let hasAlerts: Bool                                         // نقطة حمراء على الجرس

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("صباح الخير، \(MockData.parentName)")
                    .font(.title2.bold())
                    .foregroundStyle(Color.textPrimary)
                Text(Date.now.arabicFullDay)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            NavigationLink {
                NotificationsView()
            } label: {
                bellIcon
            }
        }
    }

    private var bellIcon: some View {
        Image(systemName: "bell.fill")
            .font(.title3)
            .foregroundStyle(Color.brandPrimary)
            .frame(width: 44, height: 44)
            .background(.white, in: Circle())
            .overlay(alignment: .topTrailing) {
                if hasAlerts {
                    Circle()
                        .fill(Color.danger)
                        .frame(width: 10, height: 10)
                }
            }
    }
}

// آخر النشاطات مع تنبيه الحساسات فوقها
private struct RecentActivitySection: View {
    let alert: AttentionAlert?
    let events: [TripEvent]

    var body: some View {
        HStack {
            Text("آخر النشاطات")
                .font(.headline)
            Spacer()
            NavigationLink("عرض الكل") { NotificationsView() }
                .font(.subheadline.bold())
        }
        if let alert {
            AlertCard(alert: alert)
        }
        if events.isEmpty {
            Text("لا توجد نشاطات بعد اليوم")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .cardStyle()
        } else {
            ForEach(events) { EventRow(event: $0) }
        }
    }
}

#Preview {
    NavigationStack { HomeView() }.previewEnvironment()
}
