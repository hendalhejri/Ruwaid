import Foundation                                      // ISO8601DateFormatter

// كل اللي يحتاجه التطبيق من حالة الرحلة (بلاغات الغياب انتقلت لـ FirebaseAbsenceService) — الـ ViewModels تعرف هذا الـ protocol بس
protocol TripRemoteService {
    func fetchTrip() async throws -> LiveTrip                          // يقرأ حالة الرحلة
    func updateTripLocation(_ update: TripLocationUpdate) async throws // يكتب موقع الباص
    func markTripAbsent() async throws                                 // يعلّم الطالب غائب
    func sendLeaderMessage(_ message: LeaderMessage) async throws      // يرسل رسالة للقائد
}

// التنفيذ الحقيقي — الطلبات نفسها في FirebaseClient المشترك
final class FirebaseTripService: TripRemoteService {
    private let client: FirebaseRequesting             // الطلبات الأساسية (GET / PATCH / POST)
    private let dateFormatter = ISO8601DateFormatter() // يحوّل التاريخ لنص عالمي مثل 2026-11-28T10:00:00Z

    // التطبيق يستخدم العميل الحقيقي
    convenience init() {
        self.init(client: FirebaseClient())
    }

    // الاختبارات تقدر تمرر عميل وهمي
    init(client: FirebaseRequesting) {
        self.client = client
    }

    func fetchTrip() async throws -> LiveTrip {
        try await client.get(LiveTrip.self, path: Config.Firebase.tripPath, query: [])   // GET /trip.json
    }

    func updateTripLocation(_ update: TripLocationUpdate) async throws {
        let body: [String: Any] = [
            TripField.lat: update.latitude,                                  // خط العرض
            TripField.lng: update.longitude,                                 // خط الطول
            TripField.speedKmh: update.speedKmh,                             // السرعة
            TripField.updatedAt: dateFormatter.string(from: update.updatedAt), // وقت الإرسال
            TripField.source: update.source                                  // المصدر
        ]
        try await client.send(body, to: Config.Firebase.tripPath, method: .patch)   // PATCH: ما يمسح باقي حقول الرحلة
    }

    func markTripAbsent() async throws {
        try await client.send([TripField.absent: true], to: Config.Firebase.tripPath, method: .patch)
    }

    func sendLeaderMessage(_ message: LeaderMessage) async throws {
        let body: [String: Any] = [
            MessageField.from: message.senderName,     // المرسل
            MessageField.text: message.text            // النص
        ]
        try await client.send(body, to: Config.Firebase.messagesPath, method: .post)
    }
}
