import SwiftUI

// بطاقة موقع الباص في الرئيسية
struct BusLocationCard: View {
    @EnvironmentObject private var session: LiveTripViewModel   // الوقت المتبقي والمسافة الحقيقيين

    // "يصل المدرسة بعد ٨ دقائق" أو "—" لو ما توفر وقت حقيقي (بدل رقم وهمي)
    private var etaText: String {
        guard let minutes = session.etaMinutes else { return L10n.tr("يصل المدرسة بعد —") }   // مترجم حسب لغة التطبيق
        return minutes == 1 ? L10n.tr("يصل المدرسة بعد \(minutes.arabic) دقيقة")      // نفس الجملة العربية، وتنترجم كاملة
                            : L10n.tr("يصل المدرسة بعد \(minutes.arabic) دقائق")    // الجمع
    }

    // "٣٫٢ كم" أو "—" لو ما وصلت قراءة GPS حقيقية بعد
    private var remainingDistanceText: String {
        guard let meters = session.remainingDistanceMeters else { return "—" }
        return L10n.tr("\(String(format: "%.1f", meters / 1000)) كم")   // الرقم بنفس التنسيق، والوحدة مترجمة
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("موقع الباص")
                    .font(.headline)
                Spacer()
                if session.isBusDelayed {
                    DelayedBadge()
                } else {
                    LiveBadge()
                }
            }
            routeStrip
            HStack {
                Text(etaText)
                    .font(.subheadline.bold())
                Spacer()
                Text(remainingDistanceText)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .foregroundStyle(Color.textPrimary)
        .cardStyle(padding: 20)
    }

    // شريط بسيط من البيت للمدرسة
    private var routeStrip: some View {
        HStack(spacing: 0) {
            Image(systemName: "house.fill").foregroundStyle(Color.brandPrimary)
            Rectangle().fill(Color.brandPrimary).frame(height: 4)
            IconCircle(systemName: "bus.fill", color: .white, background: .warning, size: 36)
            Rectangle().fill(Color.brandPrimary.opacity(0.25)).frame(height: 4)
            Image(systemName: "graduationcap.fill").foregroundStyle(Color.brandPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 28)
        .background(Color.brandLight, in: RoundedRectangle(cornerRadius: 14))
    }
}
