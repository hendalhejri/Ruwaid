import Foundation                                      // URLQueryItem

// كل اللي يحتاجه التطبيق من بلاغات الغياب
protocol AbsenceRegistry {
    func submit(_ report: AbsenceReport) async throws                              // ولي الأمر يرسل بلاغ
    func fetchAbsenceUpdate(forBus busId: String) async throws -> AbsenceUpdate    // السائق: بلاغات حافلته + الجديد منها
    func fetchAbsences(forStudents studentIds: Set<String>) async throws -> [IdentifiedAbsence]   // ولي الأمر: بلاغات أطفاله (للعرض)
}

// نتيجة فحص واحد لبلاغات حافلة
struct AbsenceUpdate {
    let recent: [IdentifiedAbsence]                    // آخر بلاغات الحافلة (للسجل وحالة اليوم)، من الأقدم للأحدث
    let new: [IdentifiedAbsence]                       // اللي ما شافها السائق قبل (للتنبيه)
}

final class FirebaseAbsenceService: AbsenceRegistry {
    private let client: FirebaseRequesting             // الطلبات الأساسية
    private let newItemsFilter: NewItemsFilter         // نفس منطق "الجديد فقط" حق الأحداث

    convenience init(cursorKey: String = Config.Absences.driverCursorKey) {
        self.init(client: FirebaseClient(), cursorStore: UserDefaultsEventCursorStore(key: cursorKey))
    }

    init(client: FirebaseRequesting, cursorStore: EventCursorStoring) {
        self.client = client
        self.newItemsFilter = NewItemsFilter(cursorStore: cursorStore)
    }

    // MARK: - الكتابة

    func submit(_ report: AbsenceReport) async throws {
        try await client.send(makeBody(for: report), to: Config.Firebase.absencesPath, method: .post)   // POST: بلاغ جديد
    }

    private func makeBody(for report: AbsenceReport) -> [String: Any] {
        var body: [String: Any] = [
            AbsenceField.studentId: report.studentId,          // الطالب
            AbsenceField.busId: report.busId,                  // حافلته
            AbsenceField.date: report.date,                    // يوم الغياب
            AbsenceField.trip: report.tripName,                // ذهاب/عودة
            AbsenceField.createdAt: Config.Firebase.serverTimestamp   // وقت الخادم
        ]
        if !report.reason.isEmpty { body[AbsenceField.reason] = report.reason }   // السبب اختياري
        return body
    }

    // MARK: - القراءة

    func fetchAbsenceUpdate(forBus busId: String) async throws -> AbsenceUpdate {
        let busAbsences = try await fetchRecentAbsences().filter { $0.record.busId == busId }   // الفلترة هنا مو في الواجهة
        let newAbsences = newItemsFilter.newItems(from: busAbsences) { $0.record.createdAt }
        return AbsenceUpdate(recent: busAbsences, new: newAbsences)
    }

    func fetchAbsences(forStudents studentIds: Set<String>) async throws -> [IdentifiedAbsence] {
        try await fetchRecentAbsences().filter { studentIds.contains($0.record.studentId) }   // أطفاله فقط
    }

    // آخر البلاغات مرتبة بالوقت (ترتيب بالمفتاح فما نحتاج .indexOn)
    private func fetchRecentAbsences() async throws -> [IdentifiedAbsence] {
        let query = [
            URLQueryItem(name: "orderBy", value: Config.Events.orderByKeyValue),                 // orderBy="$key"
            URLQueryItem(name: "limitToLast", value: String(Config.Absences.recentFetchLimit))   // آخر ١٠٠
        ]
        let response = try await client.get([String: Skippable<AbsenceRecord>]?.self, path: Config.Firebase.absencesPath, query: query)
        return (response ?? [:])                                                   // null = ما فيه بلاغات
            .compactMap { key, wrapper in wrapper.value.map { IdentifiedAbsence(id: key, record: $0) } }   // نتجاوز التالف
            .sorted { $0.record.createdAt < $1.record.createdAt }                  // من الأقدم للأحدث
    }
}
