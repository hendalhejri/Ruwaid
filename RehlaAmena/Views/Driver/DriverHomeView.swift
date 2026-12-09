import SwiftUI

// رئيسية السائق: الحافلة، الحضور والغياب، وآخر التنبيهات
struct DriverHomeView: View {
    @EnvironmentObject private var session: DriverSessionViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DriverGreeting(name: session.driverName)
                if session.isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if let error = session.loadErrorMessage {
                    LoadFailedCard(message: error, onRetry: session.retry)
                } else if let message = session.unassignedMessage {
                    InfoNoticeCard(message: message)                   // ما له حافلة اليوم (أو حافلته مع بديل)
                } else {
                    BusInfoCard(busNumber: session.busNumberText,
                                schoolName: session.schoolName,
                                studentCount: session.studentCount,
                                substituteBadge: session.substituteBadgeText)
                    attendanceSummary
                    endTripSection                                   // زر إنهاء الرحلة (نفس فحص Wokwi)
                    RecentDriverAlertsSection(alerts: session.recentAlerts)
                }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    // إنهاء الرحلة: يفحص المقاعد والطلاب الراكبين قبل ما ينزل السائق
    private var endTripSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            PrimaryButton(title: session.isEndingTrip ? "جاري فحص الحافلة…" : "إنهاء الرحلة", action: session.requestEndTrip)
                .disabled(session.isEndingTrip)
            if let message = session.endTripMessage {
                InfoNoticeCard(message: message)                    // مثل "الحافلة فاضية"
            }
        }
        .alert("إنهاء الرحلة؟", isPresented: $session.isConfirmingEndTrip) {
            Button("إنهاء وفحص الحافلة", role: .destructive, action: session.endTrip)
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("نفحص وزن المقاعد والطلاب اللي للحين داخل الحافلة. لو فيه أحد تطلع شاشة التحقق.")
        }
    }

    // ملخص حضور اليوم (نفس شريط الملخص في السجل)
    private var attendanceSummary: some View {
        HStack {
            SummaryItem(value: session.presentTodayCount.arabic, label: "حاضر اليوم", color: .safe)
            Divider()
            SummaryItem(value: session.absentTodayCount.arabic, label: "غائب اليوم", color: .warning)
            Divider()
            SummaryItem(value: session.studentCount.arabic, label: "طلاب الحافلة", color: .brandPrimary)
        }
        .frame(height: 56)
        .cardStyle()
    }
}

// الترحيب والتاريخ
private struct DriverGreeting: View {
    let name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TimeGreeting.text(for: name))         // صباح الخير قبل ١٢ الظهر، ومساء الخير بعدها
                .font(.title2.bold())
                .foregroundStyle(Color.textPrimary)
            Text(Date.now.arabicFullDay)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
        }
    }
}

// بطاقة الحافلة (نفس بطاقة حالة الطفل الكحلية)
private struct BusInfoCard: View {
    let busNumber: String
    let schoolName: String
    let studentCount: Int
    let substituteBadge: String?                               // "سائق بديل حتى ..." للبديل فقط

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconCircle(systemName: "bus.fill", color: .brandPrimary, background: .busYellow, size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(busNumber)
                        .font(.headline)
                    Text(schoolName)
                        .font(.footnote)
                        .opacity(0.7)
                }
                Spacer()
            }
            Divider().overlay(.white.opacity(0.2))
            HStack {
                Label("\(studentCount.arabic) طالب", systemImage: "person.2.fill")
                    .font(.footnote.bold())
                Spacer()
                if let substituteBadge {
                    Text(substituteBadge)
                        .font(.caption.bold())
                        .foregroundStyle(Color.brandPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.busYellow, in: Capsule())    // أصفر الباص عشان يبان على الكحلي
                }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(Color.brandPrimary, in: RoundedRectangle(cornerRadius: 20))
    }
}


// آخر التنبيهات مع رابط للسجل
private struct RecentDriverAlertsSection: View {
    let alerts: [DriverAlert]

    var body: some View {
        HStack {
            Text("آخر التنبيهات")
                .font(.headline)
            Spacer()
            NavigationLink("عرض الكل") { DriverAlertsView() }
                .font(.subheadline.bold())
        }
        if alerts.isEmpty {
            Text("لا توجد تنبيهات اليوم")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .cardStyle()
        } else {
            ForEach(alerts) { EventRow(event: $0.asTripEvent) }   // نفس صف النشاط عند ولي الأمر
        }
    }
}

// فشل تحميل بيانات السائق
private struct LoadFailedCard: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(Color.danger)
            Button("إعادة المحاولة", action: onRetry)
                .font(.subheadline.bold())
        }
        .cardStyle()
    }
}

#Preview {
    NavigationStack { DriverHomeView() }
        .environmentObject(DriverSessionViewModel(driverId: "preview"))
        .previewEnvironment()
}
