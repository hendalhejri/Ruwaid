import Foundation                                      // JSONDecoder و Date
@testable import RehlaAmena                            // نوصل للأنواع الداخلية في التطبيق

// Firebase وهمي: يرجّع JSON ثابت لكل مسار بدل الشبكة — الخدمات الحقيقية تشتغل فوقه بدون تغيير
@MainActor
final class FakeFirebaseClient: FirebaseRequesting {
    var responses: [String: String] = [:]              // المسار → نص JSON (المسار الناقص = null)
    private(set) var sentRequests: [(path: String, method: HTTPMethod, body: [String: Any])] = []   // الكتابات اللي صارت مع محتواها

    func get<Value: Decodable>(_ type: Value.Type, path: String, query: [URLQueryItem]) async throws -> Value {
        let json = responses[path] ?? "null"           // مثل Firebase: مسار فاضي يرجّع null
        return try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    func send(_ body: [String: Any], to path: String, method: HTTPMethod) async throws {
        sentRequests.append((path: path, method: method, body: body))   // نسجّل بس
    }

    // حذف: نسجّله كطلب DELETE
    func delete(at path: String) async throws {
        sentRequests.append((path: path, method: .delete, body: [:]))
    }

    // كتابة مشروطة: لو المسار موجود (في responses أو انكتب قبل) ترجع false مثل 412 من Firebase
    func createIfAbsent(_ body: [String: Any], at path: String) async throws -> Bool {
        guard responses[path] == nil, !sentRequests.contains(where: { $0.path == path }) else { return false }
        sentRequests.append((path: path, method: .put, body: body))
        return true
    }
}

// مؤشر "آخر عنصر شفناه" في الذاكرة بدل UserDefaults
final class InMemoryCursorStore: EventCursorStoring {
    var lastSeenTimestamp: Double?                     // nil = أول تشغيل
}

// مسار رحلة ثابت بدل قراءة demo_bus_trip.csv من الحزمة
struct FakeTripFileLoader: TripFileLoading {
    let points: [TripPoint]
    func loadTripPoints() throws -> [TripPoint] { points }
}

// تنبيهات وهمية: نسجّل اللي انرسل بدل ما يطلع على الشاشة
@MainActor
final class RecordingNotifier: NotificationSending {
    private(set) var sent: [AppNotification] = []      // التنبيهات بالترتيب

    func requestAuthorization() async throws -> Bool { true }   // كأن المستخدم وافق
    func send(_ notification: AppNotification) async throws { sent.append(notification) }
}

// سجل أخطاء وهمي: نتأكد إن ما فيه أخطاء غير متوقعة
final class RecordingLogger: ErrorLogging {
    private(set) var contexts: [String] = []           // وين صارت الأخطاء
    func log(_ error: Error, context: String) { contexts.append(context) }
}

// أدوات تجهيز بيانات الاختبار
@MainActor
enum Fixture {
    // الوقت الحين بالملي ثانية (مثل timestamp في Firebase)
    static var nowMilliseconds: Double { Date().timeIntervalSince1970 * Config.Units.millisecondsPerSecond }

    // قبل يوم كامل بالملي ثانية
    static var yesterdayMilliseconds: Double { nowMilliseconds - 24 * 60 * 60 * Config.Units.millisecondsPerSecond }

    // تاريخ يوم بالنسبة لليوم (0 = اليوم، -1 = أمس)
    static func day(_ offset: Int) -> String { DayFormatter.string(daysFromToday: offset) }

    // /data/students: طالبان في bus_1 لولي الأمر parent_01، وطالبة في bus_1 لولي أمر ثاني، وطالبة في bus_2
    static let studentsJSON = """
    {
      "student_01": {"name": "سلمان العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_10", "grade": 2, "gender": "ذكر", "status": "onBus", "tagId": "TAG-0001", "schoolId": "school_1"},
      "student_02": {"name": "دانة العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_01", "grade": 2, "gender": "أنثى", "status": "home", "tagId": "TAG-0002", "schoolId": "school_1"},
      "student_07": {"name": "لمى الزهراني", "parentId": "parent_04", "busId": "bus_1", "stopId": "stop_10", "grade": "1", "gender": "أنثى"},
      "student_03": {"name": "مها الدوسري", "parentId": "parent_02", "busId": "bus_2", "stopId": "stop_06", "grade": 3, "gender": "أنثى"}
    }
    """

    // /data/drivers: السائق ١ بدون isSubstitute، والبديل ٤ بدون busId و code رقم (مو نص)
    static let driversJSON = """
    {
      "driver_1": {"code": "1001", "name": "سالم", "phone": "0500000901", "busId": "bus_1"},
      "driver_2": {"code": "1002", "name": "فهد", "phone": "0500000902", "busId": "bus_2"},
      "driver_4": {"code": 1004, "name": "خالد", "phone": "0500000904", "isSubstitute": true}
    }
    """

    // حافلة بسائق أساسي وتكليف بديل (فاضي = ما فيه)
    static func busJSON(primary: String, substitute: (driverId: String, from: String, to: String) = ("", "", "")) -> String {
        """
        {"plate": "plate-\(primary)", "schoolId": "school_1", "primaryDriverId": "\(primary)", "studentCount": 3,
         "substitute": {"driverId": "\(substitute.driverId)", "from": "\(substitute.from)", "to": "\(substitute.to)"}}
        """
    }

    // حدث في /events
    // causeEventId / lateMinutes / resolvedAt اختيارية (للتصعيد والوصول المتأخر)
    static func eventJSON(type: String, studentId: String, busId: String, timestamp: Double,
                          causeEventId: String? = nil, lateMinutes: Int? = nil, resolvedAt: Double? = nil) -> String {
        var extra = ""
        if let causeEventId { extra += #", "causeEventId": "\#(causeEventId)""# }
        if let lateMinutes { extra += #", "lateMinutes": \#(lateMinutes)"# }
        if let resolvedAt { extra += #", "resolvedAt": \#(resolvedAt)"# }
        return #"{"type": "\#(type)", "studentId": "\#(studentId)", "busId": "\#(busId)", "stopId": "stop_10", "timestamp": \#(timestamp)\#(extra)}"#
    }

    // مرور في /checkpoints
    static func passJSON(student: String, _ checkpoint: String, _ direction: String, timestamp: Double) -> String {
        #"{"studentId": "\#(student)", "checkpoint": "\#(checkpoint)", "direction": "\#(direction)", "busId": "bus_1", "schoolId": "school_1", "timestamp": \#(timestamp)}"#
    }

    // بلاغ في /absences
    static func absenceJSON(studentId: String, busId: String, date: String, createdAt: Double) -> String {
        #"{"studentId": "\#(studentId)", "busId": "\#(busId)", "date": "\#(date)", "createdAt": \#(createdAt)}"#
    }

    // يجمع عناصر في قاموس JSON بالمفاتيح
    static func collection(_ items: [String: String]) -> String {
        "{" + items.map { "\"\($0.key)\": \($0.value)" }.joined(separator: ",") + "}"
    }
}
