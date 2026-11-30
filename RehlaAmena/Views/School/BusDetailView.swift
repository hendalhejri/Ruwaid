import SwiftUI

// تفاصيل الباص وطلابه
struct BusDetailView: View {
    @EnvironmentObject private var dashboard: SchoolDashboardViewModel
    let bus: Bus

    var body: some View {
        let students = dashboard.studentRows(onBus: bus.busId) // طلاب هذا الباص ومكانهم
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BusCard(bus: bus)
                leaderCard
                Text("الطلاب")
                    .font(.headline)
                if students.isEmpty {
                    Text("لا توجد بيانات طلاب لهذا الباص بعد")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .cardStyle()
                } else {
                    ForEach(students) { StudentRow(student: $0) }
                }
            }
            .foregroundStyle(Color.textPrimary)
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("باص \(bus.number)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var leaderCard: some View {
        HStack(spacing: 12) {
            InitialAvatar(initial: String(bus.leader.prefix(1)))
            VStack(alignment: .leading, spacing: 3) {
                Text(bus.leader).font(.subheadline.bold())
                Text("قائد المركبة").font(.caption).foregroundStyle(Color.textSecondary)
            }
            Spacer()
            Link(destination: ContactLinks.callLeader) {
                IconCircle(systemName: "phone.fill", color: .white, background: .safe, size: 44)
            }
        }
        .cardStyle()
    }
}
