import Foundation                                      // الأنواع الأساسية

// موقع الباص للخريطة من /trip (بيانات الأطفال والتنبيهات صارت في FamilyViewModel ونقاط التفتيش)
extension LiveTripViewModel {

    // MARK: - الخريطة

    // موقع الباص من GPS، ولو ما وصلت قراءة نستخدم موقع تجريبي (يبقى ثابت عشان الخريطة دايمًا فيها دبوس)
    var busCoordinate: Coordinate {
        guard let latitude = trip.lat, let longitude = trip.lng else { return MockData.fallbackBusCoordinate }
        return Coordinate(latitude: latitude, longitude: longitude)
    }

    // إحداثية الباص الحقيقية بس (nil لو ما وصلت قراءة GPS فعلية) — عشان حساب التقدم والوقت ما يعتمد على الموقع التجريبي
    private var realBusCoordinate: Coordinate? {
        guard let latitude = trip.lat, let longitude = trip.lng else { return nil }
        return Coordinate(latitude: latitude, longitude: longitude)
    }

    // المسافة المتبقية من موقع الباص الحقيقي للمدرسة بالمتر — nil لو ما وصلت قراءة GPS حقيقية بعد
    var remainingDistanceMeters: Double? {
        guard let realBusCoordinate else { return nil }
        return GeoDistanceService().distanceInMeters(
            from: TripPoint(time: Date(), lat: realBusCoordinate.latitude, lng: realBusCoordinate.longitude),
            to: TripPoint(time: Date(), lat: MockData.schoolCoordinate.latitude, lng: MockData.schoolCoordinate.longitude))
    }

    // نسبة التقدم من المنزل للمدرسة (٠ عند البيت ... ١ عند المدرسة) — nil لو ما وصلت قراءة GPS حقيقية
    var routeProgress: Double? {
        guard let remaining = remainingDistanceMeters else { return nil }
        let total = GeoDistanceService().distanceInMeters(
            from: TripPoint(time: Date(), lat: MockData.homeCoordinate.latitude, lng: MockData.homeCoordinate.longitude),
            to: TripPoint(time: Date(), lat: MockData.schoolCoordinate.latitude, lng: MockData.schoolCoordinate.longitude))
        guard total > 0 else { return nil }
        return min(max(1 - (remaining / total), 0), 1)   // كل ما قلّت المسافة المتبقية زاد التقدم
    }

    // الوقت المتبقي بالدقائق من السرعة الحقيقية الحالية — nil لو الباص متوقف أو ما وصلت سرعة حقيقية
    var etaMinutes: Int? {
        guard let remaining = remainingDistanceMeters, let speed = trip.speedKmh, speed > 1 else { return nil }
        let hours = (remaining / 1000) / speed
        return max(1, Int((hours * 60).rounded()))
    }

    // وقت الوصول المتوقع "٧:١٥ ص" — nil لو ما قدرنا نحسب الوقت المتبقي
    var etaArrivalTimeText: String? {
        guard let minutes = etaMinutes else { return nil }
        return Date().addingTimeInterval(Double(minutes) * 60).arabicShortTime
    }
}
