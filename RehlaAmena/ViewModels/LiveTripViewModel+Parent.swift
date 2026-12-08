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

    // المسافة المتبقية من موقع الباص الحقيقي حتى نهاية المسار الشغّال (GeoLife أو الرياض، حسب /trip/routeId) بالمتر
    // نلقى أقرب نقطة على المسار لموقع الباص، ونجمع المسافة من هناك لآخر نقطة (المدرسة) — nil لو ما وصلت GPS أو المسار فاضي
    var remainingDistanceMeters: Double? {
        guard let realBusCoordinate, let nearestIndex = nearestRoutePointIndex(to: realBusCoordinate) else { return nil }
        return remainingRouteDistanceMeters(fromIndex: nearestIndex)
    }

    // نسبة التقدم على المسار (٠ عند أول نقطة ... ١ عند آخر نقطة) — nil لو ما وصلت قراءة GPS حقيقية
    var routeProgress: Double? {
        guard let remaining = remainingDistanceMeters else { return nil }
        let total = remainingRouteDistanceMeters(fromIndex: 0)
        guard total > 0 else { return nil }
        return min(max(1 - (remaining / total), 0), 1)   // كل ما قلّت المسافة المتبقية زاد التقدم
    }

    // الوقت المتبقي بالدقائق = المسافة المتبقية على المسار ÷ متوسط سرعة الحافلة الحقيقية من بيانات Geolife
    // مصدره: Geolife — نستخدم المتوسط التاريخي بدل السرعة اللحظية عشان يضل يشتغل حتى لو الباص متوقف لحظيًا
    var etaMinutes: Int? {
        guard let remaining = remainingDistanceMeters, Config.Geolife.averageSpeedKmh > 0 else { return nil }
        let hours = (remaining / 1000) / Config.Geolife.averageSpeedKmh
        return max(1, Int((hours * 60).rounded()))
    }

    // وقت الوصول المتوقع "٧:١٥ ص" — nil لو ما قدرنا نحسب الوقت المتبقي
    var etaArrivalTimeText: String? {
        guard let minutes = etaMinutes else { return nil }
        return Date().addingTimeInterval(Double(minutes) * 60).arabicShortTime
    }

    // الحافلة متأخرة: مرّت على بداية الرحلة الحالية مدة أطول من النسبة المئوية ٩٠ لمدة رحلات Geolife الحقيقية
    // مصدره: Geolife — false لو الرحلة ما بدأت بعد (ما وصل elapsedTripMinutes)
    var isBusDelayed: Bool {
        guard let elapsed = trip.elapsedTripMinutes else { return false }
        return elapsed > Config.Geolife.p90DurationMinutes
    }

    // MARK: - المسافة على المسار

    // أقرب نقطة على المسار لإحداثية معيّنة (أقل مسافة خط مستقيم) — nil لو المسار فاضي
    private func nearestRoutePointIndex(to coordinate: Coordinate) -> Int? {
        guard !routePoints.isEmpty else { return nil }
        let distanceService = GeoDistanceService()
        let from = TripPoint(time: Date(), lat: coordinate.latitude, lng: coordinate.longitude)
        let distances = routePoints.map { distanceService.distanceInMeters(from: from, to: $0) }
        guard let minDistance = distances.min() else { return nil }
        return distances.firstIndex(of: minDistance)
    }

    // مجموع مسافات القطع من نقطة معيّنة حتى نهاية المسار
    private func remainingRouteDistanceMeters(fromIndex index: Int) -> Double {
        guard routePoints.indices.contains(index), index < routePoints.count - 1 else { return 0 }
        let distanceService = GeoDistanceService()
        return zip(routePoints[index...], routePoints[(index + 1)...])
            .reduce(0) { $0 + distanceService.distanceInMeters(from: $1.0, to: $1.1) }
    }
}
