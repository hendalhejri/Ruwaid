import Foundation                                      // الأنواع الأساسية

// أسماء الأماكن: نقاط التوقف من /data/stops والمدارس من /data/schools
protocol PlacesDirectory {
    func stopNames() async throws -> [String: String]                    // stopId → اسم الحي
    func schoolName(withId schoolId: String) async throws -> String?     // nil لو المدرسة مو موجودة
}

final class FirebasePlacesService: PlacesDirectory {
    private let client: FirebaseRequesting             // الطلبات الأساسية

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    func stopNames() async throws -> [String: String] {
        let stops = try await client.get([String: Skippable<NamedPlace>]?.self, path: FirebasePath.collection(Config.Firebase.stopsPath), query: [])
        return (stops ?? [:]).compactMapValues { $0.value?.name }        // نتجاوز المحطة الناقصة
    }

    func schoolName(withId schoolId: String) async throws -> String? {
        try await client.get(NamedPlace?.self, path: FirebasePath.item(schoolId, in: Config.Firebase.schoolsPath), query: [])?.name
    }
}

// أي مكان له اسم (محطة أو مدرسة) — باقي الحقول (lat, lng...) ما نحتاجها هنا
private struct NamedPlace: Decodable {
    let name: String
}
