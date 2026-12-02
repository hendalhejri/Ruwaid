import Foundation                                      // URLQueryItem

// يتابع /events ويرجّع الأحداث الجديدة فقط
protocol TripEventFeed {
    func fetchNewEvents() async throws -> [IdentifiedTripEvent]        // الأحداث اللي صارت بعد آخر فحص، من الأقدم للأحدث
    func fetchEventUpdate() async throws -> TripEventUpdate            // آخر الأحداث (للسجل) + الجديد منها (للتنبيه) بطلب واحد
    func fetchRecentEvents() async throws -> [IdentifiedTripEvent]     // آخر الأحداث للعرض فقط (ما يحرّك مؤشر التنبيهات)
}

// نتيجة فحص واحد
struct TripEventUpdate {
    let recent: [IdentifiedTripEvent]                  // آخر الأحداث (للسجل)، من الأقدم للأحدث
    let new: [IdentifiedTripEvent]                     // اللي ما شفناها قبل (للتنبيه)
}

// يكتب حدث جديد في /events (تستخدمه شاشة المحاكاة، ولاحقًا ESP32 يكتب مباشرة)
protocol TripEventPublishing {
    func publish(_ type: TripEventType, studentId: String, busId: String, stopId: String) async throws
    func publishAnomaly(studentId: String, busId: String, checkpoint: CheckpointKind) async throws   // قراءة غير متوقعة
    func createDerived(_ alert: DueAlert) async throws -> Bool          // تنبيه مهلة/تصعيد بمفتاح ثابت (مرة وحدة)
    func resolve(eventId: String) async throws                          // تم الحل: السائق تحقق، أو الطالب وصل متأخر
}

// التنفيذ فوق Firebase REST
final class FirebaseEventService: TripEventFeed, TripEventPublishing {
    private let client: FirebaseRequesting             // الطلبات الأساسية
    private let newItemsFilter: NewItemsFilter         // يتذكر آخر timestamp ويرجّع الجديد فقط

    // cursorKey: كل دور (ولي أمر / سائق) له مؤشر خاص عشان ما ياخذ واحد أحداث الثاني على نفس الجهاز
    convenience init(cursorKey: String = Config.Events.parentCursorKey) {
        self.init(client: FirebaseClient(), cursorStore: UserDefaultsEventCursorStore(key: cursorKey))
    }

    init(client: FirebaseRequesting, cursorStore: EventCursorStoring) {
        self.client = client
        self.newItemsFilter = NewItemsFilter(cursorStore: cursorStore)
    }

    // MARK: - القراءة

    func fetchNewEvents() async throws -> [IdentifiedTripEvent] {
        try await fetchEventUpdate().new
    }

    func fetchEventUpdate() async throws -> TripEventUpdate {
        let recentEvents = try await fetchRecentEvents()                   // آخر الأحداث مرتبة بالوقت
        let newEvents = newItemsFilter.newItems(from: recentEvents) { $0.record.timestamp }   // الجديد فقط
        return TripEventUpdate(recent: recentEvents, new: newEvents)
    }

    // يقرأ آخر الأحداث (بالمفتاح، فما نحتاج .indexOn) ويرتبها بالوقت
    func fetchRecentEvents() async throws -> [IdentifiedTripEvent] {
        let query = [
            URLQueryItem(name: "orderBy", value: Config.Events.orderByKeyValue),               // orderBy="$key"
            URLQueryItem(name: "limitToLast", value: String(Config.Events.recentFetchLimit))   // آخر ٥٠
        ]
        let response = try await client.get([String: Skippable<TripEventRecord>]?.self, path: Config.Firebase.eventsPath, query: query)
        return makeIdentifiedEvents(from: response ?? [:])                 // null (ما فيه أحداث) = قاموس فاضي
    }

    // القاموس → قائمة مرتبة، ونتجاوز الأحداث التالفة
    private func makeIdentifiedEvents(from response: [String: Skippable<TripEventRecord>]) -> [IdentifiedTripEvent] {
        response
            .compactMap { key, wrapper in wrapper.value.map { IdentifiedTripEvent(id: key, record: $0) } }
            .sorted { $0.record.timestamp < $1.record.timestamp }          // من الأقدم للأحدث
    }

    // MARK: - الكتابة

    func publish(_ type: TripEventType, studentId: String, busId: String, stopId: String) async throws {
        let body: [String: Any] = [
            TripEventField.type: type.rawValue,                            // مثل "boarded"
            TripEventField.studentId: studentId,                           // الطالب
            TripEventField.busId: busId,                                   // الحافلة
            TripEventField.stopId: stopId,                                 // المحطة
            TripEventField.timestamp: Config.Firebase.serverTimestamp      // وقت الخادم (ما نعتمد على ساعة الجوال)
        ]
        try await client.send(body, to: Config.Firebase.eventsPath, method: .post)   // POST: مفتاح جديد لكل حدث
    }

    func publishAnomaly(studentId: String, busId: String, checkpoint: CheckpointKind) async throws {
        let body: [String: Any] = [
            TripEventField.type: TripEventType.anomaly.rawValue,
            TripEventField.studentId: studentId,
            TripEventField.busId: busId,
            ExtraEventField.checkpoint: checkpoint.rawValue,               // وين صارت القراءة
            TripEventField.timestamp: Config.Firebase.serverTimestamp
        ]
        try await client.send(body, to: Config.Firebase.eventsPath, method: .post)
    }

    func createDerived(_ alert: DueAlert) async throws -> Bool {
        var body: [String: Any] = [
            TripEventField.type: alert.type.rawValue,
            TripEventField.studentId: alert.studentId,
            TripEventField.timestamp: Config.Firebase.serverTimestamp
        ]
        if let busId = alert.busId { body[TripEventField.busId] = busId }
        if let cause = alert.causeEventId { body[ExtraEventField.causeEventId] = cause }
        if let late = alert.lateMinutes { body[ExtraEventField.lateMinutes] = late }      // دقائق التأخير
        return try await client.createIfAbsent(body, at: FirebasePath.item(alert.eventId, in: Config.Firebase.eventsCollectionPath))
    }

    func resolve(eventId: String) async throws {
        try await client.send([ExtraEventField.resolvedAt: Config.Firebase.serverTimestamp],
                              to: FirebasePath.item(eventId, in: Config.Firebase.eventsCollectionPath), method: .patch)
    }
}
