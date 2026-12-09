import Foundation                                      // الأنواع الأساسية

// أسماء الأماكن: نقاط التوقف من /data/stops والمدارس من /data/schools
protocol PlacesDirectory {
    func stops() async throws -> [String: Stop]                          // stopId → المحطة (اسم + إحداثيات)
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

    func stops() async throws -> [String: Stop] {
        let stops = try await client.get([String: Skippable<Stop>]?.self, path: FirebasePath.collection(Config.Firebase.stopsPath), query: [])
        return (stops ?? [:]).compactMapValues(\.value)                  // نتجاوز المحطة الناقصة (مثل _info)
    }

    func stopNames() async throws -> [String: String] {
        try await stops().mapValues(\.displayName)                     // اسم الحي حسب اللغة (عربي أو nameEn)
    }

    func schoolName(withId schoolId: String) async throws -> String? {
        try await client.get(NamedPlace?.self, path: FirebasePath.item(schoolId, in: Config.Firebase.schoolsPath), query: [])?.displayName   // حسب اللغة
    }
}

// أي مكان له اسم (مدرسة) — باقي الحقول (lat, lng...) ما نحتاجها هنا
private struct NamedPlace: Decodable {
    let name: String
    let nameEn: String?                                // اسم المدرسة بالإنجليزي (اختياري)

    var displayName: String { L10n.display(arabic: name, english: nameEn) }   // نفس دالة العرض الوحيدة
}
