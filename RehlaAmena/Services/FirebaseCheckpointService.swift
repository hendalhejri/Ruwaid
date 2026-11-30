import Foundation                                      // URLQueryItem

// سجل المرور عند نقاط التفتيش في /checkpoints
protocol CheckpointLog {
    func fetchRecentPasses() async throws -> [IdentifiedCheckpointPass]   // آخر المرورات مرتبة بالوقت
    func record(_ pass: NewCheckpointPass) async throws                    // مرور جديد (المحاكاة / ESP32)
}

final class FirebaseCheckpointService: CheckpointLog {
    private let client: FirebaseRequesting             // الطلبات الأساسية

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    func fetchRecentPasses() async throws -> [IdentifiedCheckpointPass] {
        let query = [
            URLQueryItem(name: "orderBy", value: Config.Events.orderByKeyValue),                   // بالمفتاح: بدون .indexOn
            URLQueryItem(name: "limitToLast", value: String(Config.Checkpoints.recentFetchLimit))
        ]
        let response = try await client.get([String: Skippable<CheckpointPass>]?.self, path: Config.Firebase.checkpointsPath, query: query)
        return (response ?? [:])
            .compactMap { key, wrapper in wrapper.value.map { IdentifiedCheckpointPass(id: key, record: $0) } }   // نتجاوز التالف
            .sorted { $0.record.timestamp < $1.record.timestamp }
    }

    func record(_ pass: NewCheckpointPass) async throws {
        let body: [String: Any] = [
            CheckpointField.studentId: pass.studentId,
            CheckpointField.checkpoint: pass.checkpoint.rawValue,
            CheckpointField.direction: pass.direction.rawValue,
            CheckpointField.busId: pass.busId,
            CheckpointField.schoolId: pass.schoolId,
            CheckpointField.timestamp: Config.Firebase.serverTimestamp     // وقت الخادم
        ]
        try await client.send(body, to: Config.Firebase.checkpointsPath, method: .post)   // POST: مفتاح جديد لكل مرور
    }
}
