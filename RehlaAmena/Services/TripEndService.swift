import Foundation                                      // الأنواع الأساسية

// إنهاء الرحلة: يفحص الحافلة (طلاب onBus أو وزن على المقاعد) ويكتب childLeftOnBus للسائق
// مشترك بين زر السائق وصفحة المحاكاة — ونفس قاعدة زر "إنهاء الرحلة" في ESP32
protocol TripEnding {
    func endTrip(busId: String) async throws -> [String]   // معرّفات الطلاب اللي انكتب لهم (أو "unknown")، فاضي = الحافلة فاضية
}

final class TripEndService: TripEnding {
    private let studentDirectory: StudentDirectory     // طلاب الحافلة
    private let checkpointLog: CheckpointLog           // مرورهم (مين onBus)
    private let busStates: BusStateRepository          // وزن المقاعد
    private let publisher: TripEventPublishing         // childLeftOnBus
    private let inspector: TripEndInspector            // القاعدة نفسها

    convenience init() {
        self.init(studentDirectory: FirebaseStudentService(), checkpointLog: FirebaseCheckpointService(),
                  busStates: FirebaseBusStateService(), publisher: FirebaseEventService(), inspector: TripEndInspector())
    }

    init(studentDirectory: StudentDirectory, checkpointLog: CheckpointLog, busStates: BusStateRepository,
         publisher: TripEventPublishing, inspector: TripEndInspector) {
        self.studentDirectory = studentDirectory
        self.checkpointLog = checkpointLog
        self.busStates = busStates
        self.publisher = publisher
        self.inspector = inspector
    }

    func endTrip(busId: String) async throws -> [String] {
        let busStudentIds = Set(try await studentDirectory.students(onBus: busId).keys)       // طلاب هذي الحافلة
        let weight = try await busStates.state(ofBus: busId)?.seatWeightKg ?? 0               // مجموع وزن المقاعد
        let toReport = inspector.studentsToReport(busStudentIds: busStudentIds,
                                                  passes: try await checkpointLog.fetchRecentPasses(),
                                                  seatWeightKg: weight)
        for studentId in toReport {
            try await publisher.publish(.childLeftOnBus, studentId: studentId, busId: busId, stopId: "")   // للسائق أول
        }
        return toReport
    }
}
