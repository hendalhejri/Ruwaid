#if DEBUG   // أداة عرض فقط — ما تنبني في نسخة المتجر (Release)، عشان ما يوصل كود مسح للمستخدمين
import Foundation                                      // NSNull

// "بدء يوم جديد" في المحاكاة: يمسح بيانات اليوم التشغيلية ويرجّع كل الطلاب للبيت
// يمسح: /checkpoints و /events و /busState — وما يلمس /data (إلا status) ولا /absences ولا /trip
protocol DemoDayResetting {
    func startNewDay() async throws -> Int             // يرجّع عدد الطلاب اللي رجعوا للبيت
}

final class DemoDayResetService: DemoDayResetting {
    private let client: FirebaseRequesting             // الطلبات الأساسية
    private let studentDirectory: StudentDirectory     // كل الطلاب (عشان نرجّع status)

    convenience init() {
        let client = FirebaseClient()
        self.init(client: client, studentDirectory: FirebaseStudentService(client: client))
    }

    init(client: FirebaseRequesting, studentDirectory: StudentDirectory) {
        self.client = client
        self.studentDirectory = studentDirectory
    }

    func startNewDay() async throws -> Int {
        for path in Self.operationalPaths {
            try await client.delete(at: path)          // مرور اليوم، والتنبيهات، ووزن المقاعد
        }
        let studentIds = try await studentDirectory.allStudents().keys
        for studentId in studentIds {
            try await resetStatus(of: studentId)
        }
        return studentIds.count
    }

    // المسارات التشغيلية فقط — البيانات الأساسية والغياب والموقع ما تنمسح
    private static let operationalPaths = [
        Config.Firebase.checkpointsPath,               // /checkpoints.json
        Config.Firebase.eventsPath,                    // /events.json
        Config.Firebase.busStateCollectionPath         // /busState.json
    ]

    // status = home ليوم اليوم، و tripLeg يتمسح (NSNull = null في Firebase = حذف الحقل)
    private func resetStatus(of studentId: String) async throws {
        let body: [String: Any] = [
            StudentStatusField.status: StudentLocation.home.statusValue,
            StudentStatusField.statusDay: DayFormatter.today,
            StudentStatusField.tripLeg: NSNull()
        ]
        try await client.send(body, to: FirebasePath.item(studentId, in: Config.Firebase.studentsPath), method: .patch)
    }
}
#endif
