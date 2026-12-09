import SwiftUI

// الرئيسية لولي الأمر
struct HomeView: View {
    @EnvironmentObject private var family: FamilyViewModel     // أطفال ولي الأمر الحقيقيين وأحداثهم

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HomeHeader(parentName: family.parentName, hasAlerts: family.hasAttentionAlerts)  // الترحيب والجرس
                if family.isLoading && family.childCards.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)          // أول تحميل للأطفال
                }
                ForEach(family.childCards) { child in                  // نفس البطاقة لكل طفل
                    NavigationLink {
                        ChildProfileView(childId: child.id)
                    } label: {
                        let status = family.status(ofChild: child.id)
                        ChildStatusCard(child: child,
                                        legTitle: family.legTitle(ofChild: child.id),
                                        statusTitle: status.title,
                                        statusKind: status.kind,
                                        steps: family.steps(ofChild: child.id))
                    }
                    .buttonStyle(.plain)
                }
                NavigationLink {
                    MapScreen()
                } label: {
                    BusLocationCard()
                }
                .buttonStyle(.plain)
                RecentActivitySection(alert: family.homeAlert, events: family.recentEvents, leaderCallURL: family.leaderCallURL)
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// الترحيب وزر التنبيهات
private struct HomeHeader: View {
    let parentName: String                                      // اسم ولي الأمر من /data/parents
    let hasAlerts: Bool                                         // نقطة حمراء على الجرس

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(TimeGreeting.text(for: parentName))   // صباح الخير قبل ١٢ الظهر، ومساء الخير بعدها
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
    let leaderCallURL: URL                                      // اتصال بقائد المركبة الحقيقي

    var body: some View {
        HStack {
            Text("آخر النشاطات")
                .font(.headline)
            Spacer()
            NavigationLink("عرض الكل") { NotificationsView() }
                .font(.subheadline.bold())
        }
        if let alert {
            AlertCard(alert: alert, leaderCallURL: leaderCallURL)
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
