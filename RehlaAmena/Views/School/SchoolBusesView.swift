import SwiftUI

// الباصات وملخص اليوم
struct SchoolBusesView: View {
    @EnvironmentObject private var dashboard: SchoolDashboardViewModel   // الحافلات والطلاب والتنبيهات الحقيقية

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(MockData.schoolDisplayName)   // اسم المدرسة حسب اللغة
                        .font(.title2.bold())
                    Text("رحلة الذهاب · \(Date.now.arabicFullDay)")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                daySummary
                Text("الباصات")
                    .font(.headline)
                    .padding(.top, 4)
                ForEach(dashboard.busCards) { bus in
                    NavigationLink {
                        BusDetailView(bus: bus)
                    } label: {
                        BusCard(bus: bus)
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(Color.textPrimary)
            .padding(24)
        }
        .background(Color.appBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    // ملخص اليوم
    private var daySummary: some View {
        HStack {
            SummaryItem(value: dashboard.busCount.arabic, label: "باصات", color: .brandPrimary)
            Divider()
            SummaryItem(value: L10n.tr("\(dashboard.studentsOnBoardCount.arabic) من \(dashboard.totalStudentsCount.arabic)"), label: "طالب في الباصات", color: .safe)   // "٣ من ١٠" / "3 of 10"
            Divider()
            SummaryItem(value: dashboard.alerts.count.arabic, label: "تحتاج انتباه", color: .warning)
            Divider()
            // خانة رابعة: عدد الطلاب الغائبين اليوم من بلاغات /absences
            SummaryItem(value: dashboard.absentTodayCount.arabic, label: "غائب اليوم", color: .textSecondary)
        }
        .frame(height: 56)
        .cardStyle()
    }
}

#Preview {
    NavigationStack { SchoolBusesView() }.previewEnvironment()
}
