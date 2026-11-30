import SwiftUI
import MapKit                                          // الخريطة

// خريطة موقع الباص
struct MapScreen: View {
    @EnvironmentObject private var session: LiveTripViewModel

    var body: some View {
        Map {
            MapPolyline(coordinates: [MockData.homeCoordinate.mapPoint, session.busCoordinate.mapPoint, MockData.schoolCoordinate.mapPoint])
                .stroke(Color.brandPrimary, lineWidth: 6)
            Annotation("المنزل", coordinate: MockData.homeCoordinate.mapPoint) {
                IconCircle(systemName: "house.fill", color: .brandPrimary, background: .busYellow, size: 36)
            }
            Annotation("الباص", coordinate: session.busCoordinate.mapPoint) {
                IconCircle(systemName: "bus.fill", color: .white, background: .warning, size: 44)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
            }
            Annotation("المدرسة", coordinate: MockData.schoolCoordinate.mapPoint) {
                IconCircle(systemName: "graduationcap.fill", color: .white, background: .brandPrimary, size: 40)
            }
        }
        .safeAreaInset(edge: .top) { MapStatusBar() }
        .safeAreaInset(edge: .bottom) { TripSheet() }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// Coordinate → نوع الخريطة (التحويل في الواجهة لأنها الوحيدة اللي تعرف MapKit)
private extension Coordinate {
    var mapPoint: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

// الشريط العلوي فوق الخريطة
private struct MapStatusBar: View {
    var body: some View {
        HStack {
            Text("باص رقم ١٢ · في الطريق للمدرسة")
                .font(.subheadline.bold())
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
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("يصل المدرسة بعد")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                    Text("٨ دقائق")
                        .font(.title.bold())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("الوصول المتوقع")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                    Text("٧:١٥ ص")
                        .font(.title3.bold())
                        .foregroundStyle(Color.brandPrimary)
                }
            }
            ProgressView(value: 0.6)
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
