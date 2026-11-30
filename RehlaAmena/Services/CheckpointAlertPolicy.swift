import Foundation                                      // Date

// مين يستقبل كل نوع حدث
enum AlertAudience: CaseIterable {
    case driver                                        // سائق الحافلة
    case parent                                        // ولي أمر الطالب
    case school                                        // المدرسة
}

// تنبيه مستحق الحين (بعد مهلة) — مفتاحه ثابت فلو كتبه أكثر من جهاز ما يتكرر
struct DueAlert: Equatable {
    let eventId: String                                // المفتاح الثابت في /events
    let type: TripEventType                            // النوع
    let studentId: String                              // الطالب (أو "unknown")
    let busId: String?                                 // الحافلة
    let causeEventId: String?                          // الحدث الأصلي (للتصعيد)
}

// قواعد المهل والتصعيد — منطق بحت يحسبه أي تطبيق شغّال (ما عندنا خادم)
struct CheckpointAlertPolicy {
    let escalationTimeout: TimeInterval                // مهلة السائق قبل التصعيد
    let missedEntryTimeout: TimeInterval               // نزل من الباص وما دخل المدرسة
    let missedBoardingTimeout: TimeInterval            // طلع من المدرسة وما ركب الباص

    static let unknownStudentId = "unknown"            // الوزن كشف أحد بدون ما نعرف هويته

    init(escalationTimeout: TimeInterval = Config.Checkpoints.escalationTimeout,
         missedEntryTimeout: TimeInterval = Config.Checkpoints.missedEntryTimeout,
         missedBoardingTimeout: TimeInterval = Config.Checkpoints.missedBoardingTimeout) {
        self.escalationTimeout = escalationTimeout
        self.missedEntryTimeout = missedEntryTimeout
        self.missedBoardingTimeout = missedBoardingTimeout
    }

    // MARK: - مين يستقبل

    static func audience(for record: TripEventRecord) -> Set<AlertAudience> {
        switch record.type {
        case .childLeftOnBus: [.driver]                                            // السائق أول
        case .childLeftOnBusEscalated:
            record.studentId == unknownStudentId ? [.school] : [.school, .parent]  // وزن بدون طالب معروف = المدرسة فقط
        case .anomaly: [.driver, .school]
        case .missedSchoolEntry, .missedBusBoarding: [.parent, .school]
        case .busApproaching: [.parent]
        case .boarded, .droppedAtSchool, .droppedAtHome: [.parent]                 // الأنواع القديمة (صارت من /checkpoints)
        }
    }

    // MARK: - نزل وما دخل / طلع وما ركب

    // studentBus: busId لكل طالب (عشان نحطه في الحدث)
    func missedCheckpointAlerts(timelines: [String: LocationTimeline], studentBus: [String: String],
                                now: Date, existingEventIds: Set<String>) -> [DueAlert] {
        timelines.compactMap { studentId, timeline in
            guard let last = timeline.transitions.last else { return nil }
            let (type, timeout): (TripEventType, TimeInterval)
            switch timeline.location {
            case .offBus: (type, timeout) = (.missedSchoolEntry, missedEntryTimeout)
            case .offSchool: (type, timeout) = (.missedBusBoarding, missedBoardingTimeout)
            default: return nil                                                    // مكانه طبيعي
            }
            let eventId = "\(type.rawValue)_\(last.passId)"                         // مفتاح ثابت لكل مرور
            guard !existingEventIds.contains(eventId), hasElapsed(timeout, since: last.timestamp, now: now) else { return nil }
            return DueAlert(eventId: eventId, type: type, studentId: studentId, busId: studentBus[studentId], causeEventId: last.passId)
        }
        .sorted { $0.eventId < $1.eventId }
    }

    // MARK: - التصعيد

    // childLeftOnBus ما انحل خلال المهلة → childLeftOnBusEscalated (مرة وحدة لكل حدث)
    func escalations(events: [IdentifiedTripEvent], now: Date) -> [DueAlert] {
        let existingIds = Set(events.map(\.id))
        return events
            .filter { $0.record.type == .childLeftOnBus && $0.record.resolvedAt == nil }        // ما ضغط "تحققت"
            .filter { hasElapsed(escalationTimeout, since: $0.record.timestamp, now: now) }
            .map { escalation(for: $0) }
            .filter { !existingIds.contains($0.eventId) }                                      // انكتب من قبل
    }

    // التصعيد فورًا (زر "تجاوز المهلة الآن" في المحاكاة)
    func escalation(for event: IdentifiedTripEvent) -> DueAlert {
        DueAlert(eventId: "\(event.id)_escalated", type: .childLeftOnBusEscalated,
                 studentId: event.record.studentId, busId: event.record.busId, causeEventId: event.id)
    }

    private func hasElapsed(_ timeout: TimeInterval, since milliseconds: Double, now: Date) -> Bool {
        now.timeIntervalSince(Date(millisecondsSince1970: milliseconds)) >= timeout
    }
}
