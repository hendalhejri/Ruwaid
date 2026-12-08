import Foundation                                      // Date

// تنبيه "الحافلة قريبة" لولي الأمر لما يقرّب الباص من نقطة توقف طفله — منطق بحت مثل CheckpointAlertPolicy
struct ProximityAlertPolicy {
    let radiusMeters: Double
    let distanceService: DistanceMeasuring

    init(radiusMeters: Double = Config.Proximity.approachRadiusMeters,
         distanceService: DistanceMeasuring = GeoDistanceService()) {
        self.radiusMeters = radiusMeters
        self.distanceService = distanceService
    }

    // studentStops: stopId لكل طالب، studentBus: busId لكل طالب (نتأكد إنه فعلاً على هذي الحافلة)
    // مفتاح الحدث ثابت لكل (طالب، محطة، يوم) عشان ينكتب مرة وحدة باليوم حتى لو فضل الباص بالنطاق عدة قراءات
    func busApproachingAlerts(busCoordinate: Coordinate, busId: String, stops: [String: Stop],
                              studentStops: [String: String], studentBus: [String: String],
                              day: String, existingEventIds: Set<String>,
                              eventKeySuffix: String = "") -> [DueAlert] {   // ذيل المفتاح لمسار غير الافتراضي
        studentStops.compactMap { studentId, stopId -> DueAlert? in
            guard studentBus[studentId] == busId,
                  let coordinate = stops[stopId]?.coordinate else { return nil }
            let distance = distanceService.distanceInMeters(
                from: TripPoint(time: Date(), lat: busCoordinate.latitude, lng: busCoordinate.longitude),
                to: TripPoint(time: Date(), lat: coordinate.latitude, lng: coordinate.longitude))
            guard distance <= radiusMeters else { return nil }
            let eventId = "busApproaching_\(studentId)_\(stopId)_\(day)\(eventKeySuffix)"   // GeoLife: نفس المفتاح القديم
            guard !existingEventIds.contains(eventId) else { return nil }
            return DueAlert(eventId: eventId, type: .busApproaching, studentId: studentId, busId: busId, causeEventId: nil)
        }
        .sorted { $0.eventId < $1.eventId }
    }
}
