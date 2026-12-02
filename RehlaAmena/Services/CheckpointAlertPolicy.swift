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
    let causeEventId: String?                          // الحدث الأصلي (المرور للمهل، أو التنبيه اللي ينحل)
    var lateMinutes: Int? = nil                        // للوصول المتأخر بس

    // الوصول المتأخر يحل تنبيه المهلة القديم (causeEventId)
    var resolvesEventId: String? { type.isLateResolution ? causeEventId : nil }
}

extension TripEventType {
    // تنبيه المهلة اللي ينحل بمرور معيّن → (نوع تنبيه الحل، المكان اللي يحله)
    var lateResolution: (type: TripEventType, arrivedAt: StudentLocation)? {
        switch self {
        case .missedSchoolEntry: (.lateSchoolEntry, .atSchool)          // دخل المدرسة بعدها
        case .missedBusBoarding: (.lateBusBoarding, .onBusReturn)       // ركب باص العودة بعدها
        default: nil
        }
    }

    var isLateResolution: Bool { self == .lateSchoolEntry || self == .lateBusBoarding }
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
        case .lateSchoolEntry, .lateBusBoarding: [.parent, .school]             // نفس اللي وصلهم التنبيه الأول
        case .busApproaching: [.parent]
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

    // MARK: - وصل متأخر (يحل تنبيه المهلة)

    // تنبيه مهلة ما انحل، والمرور اللي بعد سببه مباشرة هو الدخول/الركوب المتوقع → تنبيه ✅ ويحل القديم
    // مفتاحه ثابت ({missedId}_resolved) فلو حسبه أكثر من جهاز ينكتب مرة وحدة
    func lateResolutions(timelines: [String: LocationTimeline], events: [IdentifiedTripEvent]) -> [DueAlert] {
        events.compactMap { event -> DueAlert? in
            guard event.record.resolvedAt == nil,                                    // ما انحل للحين
                  let resolution = event.record.type.lateResolution,                 // نوعه ينحل بمرور
                  let causePassId = event.record.causeEventId,                       // المرور اللي سبّبه
                  let transitions = timelines[event.record.studentId]?.transitions,
                  let index = transitions.firstIndex(where: { $0.passId == causePassId }),
                  index + 1 < transitions.count else { return nil }
            let cause = transitions[index]                                           // نزل / طلع
            let arrival = transitions[index + 1]                                     // الانتقال اللي بعده
            guard arrival.to == resolution.arrivedAt else { return nil }             // لازم يكون الدخول/الركوب
            return DueAlert(eventId: "\(event.id)_resolved", type: resolution.type,
                            studentId: event.record.studentId, busId: event.record.busId, causeEventId: event.id,
                            lateMinutes: Self.minutes(from: cause.timestamp, to: arrival.timestamp))
        }
        .sorted { $0.eventId < $1.eventId }
    }

    // التأخير = من النزول/الخروج لين الدخول/الركوب، بالدقائق (أقل شي دقيقة)
    static func minutes(from start: Double, to end: Double) -> Int {
        max(1, Int(((end - start) / Config.Units.millisecondsPerSecond / 60).rounded()))
    }

    // التنبيهات المحلولة: عليها resolvedAt، أو فيه تنبيه وصول متأخر يشير لها (لو resolvedAt ما وصل للحين)
    static func resolvedEventIds(in events: [IdentifiedTripEvent]) -> Set<String> {
        Set(events.filter { $0.record.resolvedAt != nil }.map(\.id))
            .union(events.filter { $0.record.type.isLateResolution }.compactMap(\.record.causeEventId))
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
