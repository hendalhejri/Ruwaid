import Foundation                                      // الأنواع الأساسية

// بيانات السائقين والحافلات من /data/drivers و /data/buses
protocol DriverDirectory {
    func driver(withCode code: String) async throws -> IdentifiedDriver?         // يدور على السائق اللي code حقه يطابق الرمز
    func driver(withId driverId: String) async throws -> DriverProfile?          // بمفتاحه (بعد الدخول)
    func allDrivers() async throws -> [IdentifiedDriver]                         // كل السائقين (لاختيار البديل)
    func allBuses() async throws -> [String: BusProfile]                         // كل الحافلات (لتحديد التكليف)
    func bus(withId busId: String) async throws -> BusProfile?                   // nil لو الحافلة مو موجودة
    func setSubstitute(_ assignment: SubstituteAssignment, forBus busId: String) async throws   // تكليف/إلغاء (إدارة المدرسة)
}

final class FirebaseDriverService: DriverDirectory {
    private let client: FirebaseRequesting             // الطلبات الأساسية

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    // نقرأ كل السائقين ونقارن الحقل code — الترتيب بـ orderBy="code" يحتاج .indexOn في القواعد، فنقارن هنا
    func driver(withCode code: String) async throws -> IdentifiedDriver? {
        try await allDrivers().first { $0.profile.code == code }
    }

    func driver(withId driverId: String) async throws -> DriverProfile? {
        let record = try await client.get(FirebaseDriverRecord?.self, path: FirebasePath.item(driverId, in: Config.Firebase.driversPath), query: [])
        return record?.profile
    }

    // كل /data/drivers مرتبين بالمفتاح، ونتجاوز أي سائق ناقص code
    func allDrivers() async throws -> [IdentifiedDriver] {
        let response = try await client.get([String: Skippable<FirebaseDriverRecord>]?.self, path: FirebasePath.collection(Config.Firebase.driversPath), query: [])
        return (response ?? [:])
            .compactMap { key, wrapper in wrapper.value.map { IdentifiedDriver(id: key, profile: $0.profile) } }
            .sorted { $0.id < $1.id }
    }

    func allBuses() async throws -> [String: BusProfile] {
        let response = try await client.get([String: Skippable<BusProfile>]?.self, path: FirebasePath.collection(Config.Firebase.busesPath), query: [])
        return (response ?? [:]).compactMapValues(\.value)             // نتجاوز الحافلة التالفة
    }

    func bus(withId busId: String) async throws -> BusProfile? {
        try await client.get(BusProfile?.self, path: FirebasePath.item(busId, in: Config.Firebase.busesPath), query: [])
    }

    // PUT على /data/buses/{busId}/substitute — نفس الصيغة اللي في Firebase (فاضي = إلغاء)
    func setSubstitute(_ assignment: SubstituteAssignment, forBus busId: String) async throws {
        let body: [String: Any] = [
            SubstituteField.driverId: assignment.driverId,     // البديل أو ""
            SubstituteField.from: assignment.from,             // من أو ""
            SubstituteField.to: assignment.to                  // إلى أو ""
        ]
        let path = FirebasePath.field(BusField.substitute, ofItem: busId, in: Config.Firebase.busesPath)
        try await client.send(body, to: path, method: .put)
    }
}

// شكل السائق في Firebase: code ممكن ينحفظ رقم أو نص، و isSubstitute موجود للبديل فقط
private struct FirebaseDriverRecord: Decodable {
    let code: FlexibleString                           // 1001 أو "1001"
    let name: String?                                  // اختياري
    let nameEn: String?                                // الاسم بالإنجليزي (اختياري)
    let phone: FlexibleString?                         // اختياري (ممكن ينحفظ رقم)
    let isSubstitute: Bool?                            // true للسائق الاحتياطي، وناقص للباقين

    var profile: DriverProfile {
        DriverProfile(code: code.value, name: name, phone: phone?.value, isSubstitute: isSubstitute ?? false,
                      nameEn: nameEn)                                 // الاسم بالإنجليزي
    }
}
