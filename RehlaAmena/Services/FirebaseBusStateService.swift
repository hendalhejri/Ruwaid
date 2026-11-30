import Foundation                                      // الأنواع الأساسية

// حالة الحافلة الحية (وزن المقاعد) في /busState/{busId}
protocol BusStateRepository {
    func state(ofBus busId: String) async throws -> BusState?              // nil = ما فيه قراءة
    func setSeatWeight(_ kilograms: Double, forBus busId: String) async throws   // ESP32 أو المحاكاة
}

final class FirebaseBusStateService: BusStateRepository {
    private let client: FirebaseRequesting

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    func state(ofBus busId: String) async throws -> BusState? {
        try await client.get(BusState?.self, path: FirebasePath.item(busId, in: Config.Firebase.busStatePath), query: [])
    }

    func setSeatWeight(_ kilograms: Double, forBus busId: String) async throws {
        try await client.send([BusStateField.seatWeightKg: kilograms],
                              to: FirebasePath.item(busId, in: Config.Firebase.busStatePath), method: .patch)
    }
}
