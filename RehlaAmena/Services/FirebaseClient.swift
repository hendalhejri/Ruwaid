import Foundation                                      // URLSession و JSON

// طرق HTTP اللي نستخدمها مع Firebase REST API
enum HTTPMethod: String {
    case get = "GET"                                   // قراءة
    case put = "PUT"                                   // كتابة عنصر كامل في مسار محدد (يستبدله)
    case patch = "PATCH"                               // تعديل حقول محددة بدون مسح الباقي
    case post = "POST"                                 // إضافة عنصر جديد بمفتاح يولّده Firebase
    case delete = "DELETE"                             // حذف مسار كامل (بدء يوم جديد في المحاكاة)
}

// الطلبات الأساسية على Firebase — تستخدمها كل خدمات Firebase بدل ما كل وحدة تكرر نفس الكود
@MainActor                                             // نفس عزل التنفيذ (المشروع افتراضيًا على MainActor)
protocol FirebaseRequesting {
    func get<Value: Decodable>(_ type: Value.Type, path: String, query: [URLQueryItem]) async throws -> Value   // قراءة + تحويل
    func send(_ body: [String: Any], to path: String, method: HTTPMethod) async throws                       // كتابة JSON
    func createIfAbsent(_ body: [String: Any], at path: String) async throws -> Bool                         // true = انكتب، false = موجود من قبل
    func delete(at path: String) async throws                                                                // يحذف المسار وكل اللي تحته
}

// التنفيذ الحقيقي فوق URLSession
final class FirebaseClient: FirebaseRequesting {
    private let session: URLSession                    // اللي يرسل الطلبات فعليًا
    private let decoder = JSONDecoder()                // JSON → نماذج

    // نمرر URLSession عشان نقدر نبدله في الاختبارات
    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - الواجهة العامة

    func get<Value: Decodable>(_ type: Value.Type, path: String, query: [URLQueryItem] = []) async throws -> Value {
        let request = try makeRequest(path: path, method: .get, query: query)   // طلب قراءة
        let data = try await perform(request)                                   // نرسل ونستلم البايتات
        return try decode(type, from: data)                                     // نحوّلها للنوع المطلوب
    }

    func send(_ body: [String: Any], to path: String, method: HTTPMethod) async throws {
        var request = try makeRequest(path: path, method: method, query: [])    // نجهز الطلب
        request.setValue(Config.HTTP.jsonContentType, forHTTPHeaderField: Config.HTTP.contentTypeHeader) // المحتوى JSON
        request.httpBody = try encode(body)                                     // القاموس → بايتات
        _ = try await perform(request)                                          // نرسل؛ ما نحتاج الرد
    }

    // كتابة مشروطة: PUT مع if-match: null_etag ينجح بس لو المسار فاضي — فلو جهازين كتبوا نفس التنبيه ما يتكرر
    func createIfAbsent(_ body: [String: Any], at path: String) async throws -> Bool {
        var request = try makeRequest(path: path, method: .put, query: [])
        request.setValue(Config.HTTP.jsonContentType, forHTTPHeaderField: Config.HTTP.contentTypeHeader)
        request.setValue(Config.HTTP.nullETag, forHTTPHeaderField: Config.HTTP.ifMatchHeader)
        request.httpBody = try encode(body)
        do {
            _ = try await perform(request)
            return true                                                         // انكتب
        } catch TripServiceError.unexpectedStatus(let code) where code == Config.HTTP.preconditionFailedStatusCode {
            return false                                                        // جهاز ثاني كتبه قبلنا — مو خطأ
        }
    }

    func delete(at path: String) async throws {
        let request = try makeRequest(path: path, method: .delete, query: [])   // DELETE بدون محتوى
        _ = try await perform(request)
    }

    // MARK: - أدوات داخلية

    // يركّب الرابط الكامل (مع باراميترات الاستعلام لو فيه) ويجهز الطلب
    private func makeRequest(path: String, method: HTTPMethod, query: [URLQueryItem]) throws -> URLRequest {
        guard Config.Firebase.isConfigured,
              var components = URLComponents(string: Config.Firebase.baseURL + path) else {
            throw TripServiceError.notConfigured                                // الرابط فاضي أو غلط
        }
        if !query.isEmpty { components.queryItems = query }                     // مثل orderBy و limitToLast
        guard let url = components.url else { throw TripServiceError.notConfigured }
        var request = URLRequest(url: url)                                      // طلب جديد
        request.httpMethod = method.rawValue                                    // GET / PUT / PATCH / POST
        return request
    }

    // يرسل الطلب ويتأكد إن الرد 200
    private func perform(_ request: URLRequest) async throws -> Data {
        let data: Data                                                          // البايتات اللي ترجع
        let response: URLResponse                                               // معلومات الرد
        do {
            (data, response) = try await session.data(for: request)             // await: ننتظر بدون تجميد الواجهة
        } catch {
            throw TripServiceError.requestFailed(underlying: error)             // نغلّف خطأ النظام بخطأنا
        }
        try validate(response)                                                  // نتأكد من رقم الحالة
        return data
    }

    // يرمي خطأ لو رقم الحالة مو 200
    private func validate(_ response: URLResponse) throws {
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0        // 0 لو الرد مو HTTP
        guard statusCode == Config.HTTP.successStatusCode else {
            throw TripServiceError.unexpectedStatus(code: statusCode)
        }
    }

    // القاموس → JSON
    private func encode(_ body: [String: Any]) throws -> Data {
        do {
            return try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw TripServiceError.encodingFailed
        }
    }

    // JSON → النوع المطلوب
    private func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw TripServiceError.decodingFailed                               // مثلًا المسار فاضي (null) والنوع مو اختياري
        }
    }
}
