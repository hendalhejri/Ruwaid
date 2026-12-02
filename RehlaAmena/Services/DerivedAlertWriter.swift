import Foundation                                      // Date

// يكتب التنبيهات اللي حان وقتها (مهل وتصعيد) — ما عندنا خادم، فأي تطبيق شغّال يحسبها ويكتبها
// الكتابة مشروطة بمفتاح ثابت، فلو أكثر من جهاز لاحظ نفس الشي ينكتب مرة وحدة
protocol DerivedAlertWriting {
    func writeDueAlerts(passes: [IdentifiedCheckpointPass], events: [IdentifiedTripEvent],
                        studentIds: Set<String>, studentBus: [String: String], now: Date) async throws
}

struct DerivedAlertWriter: DerivedAlertWriting {
    private let publisher: TripEventPublishing         // /events
    private let policy: CheckpointAlertPolicy          // المهل
    private let resolver = StudentLocationResolver()   // المكان من المرور

    init(publisher: TripEventPublishing, policy: CheckpointAlertPolicy = CheckpointAlertPolicy()) {
        self.publisher = publisher
        self.policy = policy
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
}
