import CoreLocation                                    // نستخدم CLLocation لحساب المسافة على سطح الأرض

// يحسب المسافة بين نقطتين من الرحلة
protocol DistanceMeasuring {
    func distanceInMeters(from start: TripPoint, to end: TripPoint) -> Double
}

struct GeoDistanceService: DistanceMeasuring {
    func distanceInMeters(from start: TripPoint, to end: TripPoint) -> Double {
        let startLocation = CLLocation(latitude: start.lat, longitude: start.lng)  // النقطة الأولى
        let endLocation = CLLocation(latitude: end.lat, longitude: end.lng)        // النقطة الثانية
        return endLocation.distance(from: startLocation)                           // المسافة بالمتر
    }
}
