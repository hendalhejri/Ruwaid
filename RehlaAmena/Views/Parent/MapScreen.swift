import SwiftUI
import MapKit                                          // الخريطة

// خريطة موقع الباص
struct MapScreen: View {
    @EnvironmentObject private var session: LiveTripViewModel
    @EnvironmentObject private var family: FamilyViewModel     // عشان رقم لوحة الحافلة (بيانات حقيقية مو تجريبية)

    var body: some View {
        Map {
            MapPolyline(coordinates: [MockData.homeCoordinate.mapPoint, session.busCoordinate.mapPoint, MockData.schoolCoordinate.mapPoint])
                .stroke(Color.brandPrimary, lineWidth: 6)
            Annotation(L10n.tr("المنزل"), coordinate: MockData.homeCoordinate.mapPoint) {   // اسم الدبوس مترجم (MapKit ما يترجم تلقائيًا)
                IconCircle(systemName: "house.fill", color: .brandPrimary, background: .busYellow, size: 36)
            }
            Annotation(L10n.tr("الباص"), coordinate: session.busCoordinate.mapPoint) {   // اسم الدبوس مترجم (MapKit ما يترجم تلقائيًا)
                IconCircle(systemName: "bus.fill", color: .white, background: .warning, size: 44)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
            }
            Annotation(L10n.tr("المدرسة"), coordinate: MockData.schoolCoordinate.mapPoint) {   // اسم الدبوس مترجم (MapKit ما يترجم تلقائيًا)
                IconCircle(systemName: "graduationcap.fill", color: .white, background: .brandPrimary, size: 40)
            }
        }
        .safeAreaInset(edge: .top) { MapStatusBar(busNumberText: family.childCards.first?.bus ?? "—") }   // رقم الحافلة الحقيقي أو "—" لو ما فيه طالب محمّل بعد
        .safeAreaInset(edge: .bottom) { TripSheet(etaMinutes: session.etaMinutes, arrivalTimeText: session.etaArrivalTimeText, progress: session.routeProgress) }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// Coordinate → نوع الخريطة (التحويل في الواجهة لأنها الوحيدة اللي تعرف MapKit)
private extension Coordinate {
    var mapPoint: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

// الشريط العلوي فوق الخريطة
private struct MapStatusBar: View {
    let busNumberText: String                                   // لوحة الحافلة الحقيقية (أو "—")

    var body: some View {
        HStack {
            Text("باص \(busNumberText) · في الطريق للمدرسة")
            Spacer()
            LiveBadge()
        }
        .padding(16)
        .background(.white, in: Capsule())
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
        .padding(.horizontal, 20)
    }
}

// بطاقة الرحلة أسفل الخريطة
struct TripSheet: View {
    let etaMinutes: Int?             // الوقت المتبقي بالدقائق من السرعة الحقيقية — nil يعني ما توفرت بيانات GPS كافية
    let arrivalTimeText: String?     // وقت الوصول المتوقع كنص عربي — nil لنفس السبب
    let progress: Double?            // نسبة التقدم من المنزل للمدرسة — nil يعني ما وصلت قراءة GPS حقيقية بعد

    // "٨ دقائق" أو "—" لو ما توفر وقت حقيقي (بدل رقم وهمي)
    private var remainingText: String {
        etaMinutes.map { $0 == 1 ? L10n.tr("\($0.arabic) دقيقة") : L10n.tr("\($0.arabic) دقائق") } ?? "—"   // نفس الجملة العربية، وتنترجم كاملة
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("يصل المدرسة بعد")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                    Text(remainingText)
                        .font(.title.bold())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("الوصول المتوقع")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                    Text(arrivalTimeText ?? "—")                // "—" لو ما قدرنا نحسب (بدل وقت وهمي)
                        .font(.title3.bold())
                        .foregroundStyle(Color.brandPrimary)
                }
            }
            ProgressView(value: progress ?? 0)                  // صفر = ما وصلت قراءة حقيقية بعد (مو رقم وهمي ثابت)
                .tint(.safe)
            Divider()
            LeaderRow()
        }
        .foregroundStyle(Color.textPrimary)
        .padding(20)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}

#Preview {
    NavigationStack { MapScreen() }.previewEnvironment()
}
