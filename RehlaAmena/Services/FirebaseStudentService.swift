import Foundation                                      // الأنواع الأساسية

// يقرأ بيانات الطلاب من /data/students
protocol StudentDirectory {
    func student(withId studentId: String) async throws -> StudentProfile?       // nil لو الطالب مو موجود
    func students(onBus busId: String) async throws -> [String: StudentProfile]  // طلاب حافلة وحدة فقط (مفتاح = studentId)
    func allStudents() async throws -> [String: StudentProfile]                  // قراءة جديدة بدون الكاش (status يتغير لحظيًا)
}

final class FirebaseStudentService: StudentDirectory {
    private let client: FirebaseRequesting             // الطلبات الأساسية
    private var cache: [String: StudentProfile] = [:]  // نحفظ الطلاب اللي قريناهم عشان ما نطلبهم مع كل حدث

    convenience init() {
        self.init(client: FirebaseClient())
    }

    init(client: FirebaseRequesting) {
        self.client = client
    }

    func student(withId studentId: String) async throws -> StudentProfile? {
        if let cached = cache[studentId] { return cached }                // موجود من قبل
        let profile = try await client.get(FirebaseStudentRecord?.self, path: FirebasePath.item(studentId, in: Config.Firebase.studentsPath), query: [])?.profile   // null → nil
        cache[studentId] = profile                                       // نحفظه (لو nil ما ينحفظ شي)
        return profile
    }

    // الفلترة بالحافلة تصير هنا في الخدمة — الشاشة ما تستلم أبدًا طلاب حافلة ثانية
    // ملاحظة: الحماية الحقيقية لازم تكون في قواعد Firebase (Security Rules) لما يصير فيه تسجيل دخول حقيقي
    func students(onBus busId: String) async throws -> [String: StudentProfile] {
        let onBus = try await allStudents().filter { $0.value.busId == busId }   // طلاب هذي الحافلة فقط
        cache.merge(onBus) { _, fresh in fresh }                         // نحدّث النسخة المحفوظة
        return onBus
    }

    func allStudents() async throws -> [String: StudentProfile] {
        let all = try await client.get([String: Skippable<FirebaseStudentRecord>]?.self, path: FirebasePath.collection(Config.Firebase.studentsPath), query: [])
        return (all ?? [:]).compactMapValues { $0.value?.profile }       // نتجاوز السجلات التالفة
    }
}

// شكل الطالب في Firebase: grade ينحفظ رقم (2)، والمعرّفات ممكن تكون أرقام أو نصوص
private struct FirebaseStudentRecord: Decodable {
    let name: String                                   // الاسم
    let nameEn: String?                                // الاسم بالإنجليزي (اختياري)
    let parentId: FlexibleString                       // ولي الأمر
    let busId: FlexibleString                          // الحافلة
    let stopId: FlexibleString?                        // المحطة (اختياري)
    let grade: FlexibleString?                         // الصف: 2 أو "الثالث"
    let gender: String?                                // "ذكر" / "أنثى"
    let schoolId: FlexibleString?                      // المدرسة
    let tagId: String?                                 // بطاقة UHF
    let status: String?                                // home | onBus | atSchool

    var profile: StudentProfile {
        StudentProfile(name: name,
                       parentId: parentId.value,
                       busId: busId.value,
                       stopId: stopId?.value ?? "",   // بدون محطة = نص فاضي (ما يطابق أي اسم في /data/stops)
                       grade: grade?.value,
                       gender: gender,
                       schoolId: schoolId?.value,
                       tagId: tagId,
                       status: status,
                       nameEn: nameEn)                 // الاسم بالإنجليزي
    }
}
