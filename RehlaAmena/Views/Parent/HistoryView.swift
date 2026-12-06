import SwiftUI

// سجل الرحلات
struct HistoryView: View {
    @StateObject private var viewModel = HistoryViewModel()
    @EnvironmentObject private var family: FamilyViewModel     // بيانات مرور وغياب أطفال ولي الأمر الحقيقية

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("الفترة", selection: $viewModel.selectedPeriod) {
                    Text("هذا الأسبوع").tag(HistoryViewModel.Period.week)
                    Text("هذا الشهر").tag(HistoryViewModel.Period.month)
                }
                .pickerStyle(.segmented)
                HistorySummaryBar(summary: viewModel.summary(for: family))          // ملخص حقيقي حسب الفترة المختارة
                ForEach(viewModel.days(for: family)) { HistoryDayCard(day: $0) }    // الأيام الحقيقية حسب الفترة المختارة
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("سجل الرحلات")
    }
}

// ملخص الفترة
private struct HistorySummaryBar: View {
    let summary: HistorySummary

    var body: some View {
        HStack {
            SummaryItem(value: summary.completedTrips, label: "رحلات مكتملة", color: .safe)
            Divider()
            SummaryItem(value: summary.absences, label: "غياب", color: .textSecondary)
            Divider()
            SummaryItem(value: summary.alerts, label: "تنبيهات", color: .brandPrimary)
        }
        .frame(height: 56)
        .cardStyle()
    }
}

// بطاقة يوم
private struct HistoryDayCard: View {
    let day: HistoryDay

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(day.title)
                .font(.headline)
            ForEach(day.trips) { HistoryTripRow(trip: $0) }
        }
        .cardStyle()
    }
}

// رحلة وحدة في اليوم
struct HistoryTripRow: View {
    let trip: HistoryTrip

    var body: some View {
        HStack(spacing: 10) {
            IconCircle(
                systemName: trip.status.iconName,
                color: trip.status.isDone ? .safe : .textSecondary,
                background: trip.status.isDone ? .safeLight : .appBackground,
                size: 24
            )
            Text(trip.label)
                .font(.subheadline.bold())
                .foregroundStyle(Color.textSecondary)
            Spacer()
            Text(trip.value)
                .font(.subheadline)
                .foregroundStyle(trip.status.isDone ? Color.textPrimary : Color.textSecondary)
        }
    }
}

#Preview {
    NavigationStack { HistoryView() }.previewEnvironment()
}
