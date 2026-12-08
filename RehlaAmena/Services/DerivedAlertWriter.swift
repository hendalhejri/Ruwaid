import Foundation                                      // Date

// يكتب التنبيهات اللي حان وقتها (مهل وتصعيد) — ما عندنا خادم، فأي تطبيق شغّال يحسبها ويكتبها
// الكتابة مشروطة بمفتاح ثابت، فلو أكثر من جهاز لاحظ نفس الشي ينكتب مرة وحدة
protocol DerivedAlertWriting {
    func writeDueAlerts(passes: [IdentifiedCheckpointPass], events: [IdentifiedTripEvent],
                        studentIds: Set<String>, studentBus: [String: String], now: Date) async throws
    func writeApproachAlerts(busCoordinate: Coordinate, busId: String, stops: [String: Stop],
                             studentStops: [String: String], studentBus: [String: String],
                             existingEventIds: Set<String>, eventKeySuffix: String, now: Date) async throws
}

struct DerivedAlertWriter: DerivedAlertWriting {
    private let publisher: TripEventPublishing         // /events
    private let policy: CheckpointAlertPolicy          // المهل
    private let proximityPolicy: ProximityAlertPolicy  // اقتراب الحافلة من محطة
    private let resolver = StudentLocationResolver()   // المكان من المرور

    init(publisher: TripEventPublishing, policy: CheckpointAlertPolicy = CheckpointAlertPolicy(),
         proximityPolicy: ProximityAlertPolicy = ProximityAlertPolicy()) {
        self.publisher = publisher
        self.policy = policy
        self.proximityPolicy = proximityPolicy
    }

    func writeDueAlerts(passes: [IdentifiedCheckpointPass], events: [IdentifiedTripEvent],
                        studentIds: Set<String>, studentBus: [String: String], now: Date) async throws {
        let timelines = Dictionary(uniqueKeysWithValues: studentIds.map {
            ($0, resolver.timeline(of: $0, passes: passes, day: DayFormatter.today))
        })
        let due = policy.missedCheckpointAlerts(timelines: timelines, studentBus: studentBus, now: now,
                                                existingEventIds: Set(events.map(\.id)))
            + policy.escalations(events: events, now: now)
        for alert in due + policy.lateResolutions(timelines: timelines, events: events) {
            _ = try await publisher.createDerived(alert)   // false = جهاز ثاني كتبه — عادي
            if let resolved = alert.resolvesEventId {
                try await publisher.resolve(eventId: resolved)   // التنبيه القديم: تم الحل
            }
        }
    }

    func writeApproachAlerts(busCoordinate: Coordinate, busId: String, stops: [String: Stop],
                             studentStops: [String: String], studentBus: [String: String],
                             existingEventIds: Set<String>, eventKeySuffix: String = "", now: Date) async throws {
        let due = proximityPolicy.busApproachingAlerts(busCoordinate: busCoordinate, busId: busId, stops: stops,
                                                       studentStops: studentStops, studentBus: studentBus,
                                                       day: DayFormatter.today, existingEventIds: existingEventIds,
                                                       eventKeySuffix: eventKeySuffix)   // مفتاح منفصل لمسار الرياض
        for alert in due {
            _ = try await publisher.createDerived(alert)   // false = جهاز ثاني كتبه — عادي
        }
    }
}
