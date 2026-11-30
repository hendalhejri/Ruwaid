import Foundation                                      // الأنواع الأساسية

// بيانات أولياء الأمور من /data/parents
protocol ParentDirectory {
    func parent(withId parentId: String) async throws -> ParentProfile?              // nil لو مو موجود
    func saveParent(_ profile: ParentProfile, withId parentId: String) async throws  // للمحاكاة
}

final class FirebaseParentService: ParentDirectory {
    private let client: FirebaseRequesting             // الطلبات الأساسية
    private var cache: [String: ParentProfile] = [:]   // ما نطلب نفس ولي الأمر مع كل تحديث

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    func parent(withId parentId: String) async throws -> ParentProfile? {
        if let cached = cache[parentId] { return cached }
        let profile = try await client.get(ParentProfile?.self, path: FirebasePath.item(parentId, in: Config.Firebase.parentsPath), query: [])
        cache[parentId] = profile                      // nil ما ينحفظ
        return profile
    }

    func saveParent(_ profile: ParentProfile, withId parentId: String) async throws {
        let body: [String: Any] = [
            ParentField.name: profile.name,            // الاسم
            ParentField.phone: profile.phone           // الجوال
        ]
        try await client.send(body, to: FirebasePath.item(parentId, in: Config.Firebase.parentsPath), method: .put)
        cache[parentId] = profile
    }
}
