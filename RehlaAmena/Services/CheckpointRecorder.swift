import Foundation                                      // Date

// نتيجة تسجيل مرور
enum RecordOutcome: Equatable {
    case moved(to: StudentLocation)                    // مرور صحيح غيّر مكان الطالب
    case anomaly                                       // ما يناسب حالته → انكتب حدث anomaly وما تغيّرت الحالة
}

// يسجّل مرور طالب بنفس قواعد ESP32: يكتب المرور دائمًا، ويتحقق من حالته، ويكتب anomaly أو يحدّث status
protocol CheckpointRecording {
    func record(_ pass: NewCheckpointPass) async throws -> RecordOutcome
}

final class CheckpointRecorder: CheckpointRecording {
    private let log: CheckpointLog                     // /checkpoints
    private let events: TripEventPublishing            // /events (anomaly)
    private let client: FirebaseRequesting             // /data/students/{id}/status
    private let resolver = StudentLocationResolver()   // نفس قواعد الاستنتاج

    convenience init() {
        let client = FirebaseClient()
        self.init(log: FirebaseCheckpointService(client: client), events: FirebaseEventService(), client: client)
    }

    init(log: CheckpointLog, events: TripEventPublishing, client: FirebaseRequesting) {
        self.log = log
        self.events = events
        self.client = client
    }

    func record(_ pass: NewCheckpointPass) async throws -> RecordOutcome {
        let current = try await currentLocation(of: pass.studentId)                    // مكانه قبل المرور
        try await log.record(pass)                                                      // المرور الخام ينحفظ دائمًا
        guard let next = resolver.nextLocation(from: current, checkpoint: pass.checkpoint, direction: pass.direction) else {
            try await events.publishAnomaly(studentId: pass.studentId, busId: pass.busId, checkpoint: pass.checkpoint)
            return .anomaly
        }
        try await mirrorStatus(next, of: pass.studentId)                                // نسخة للعرض و ESP32
        return .moved(to: next)
    }

    private func currentLocation(of studentId: String) async throws -> StudentLocation {
        resolver.timeline(of: studentId, passes: try await log.fetchRecentPasses(), day: DayFormatter.today).location
    }

    // نسخة الحالة مع يومها واتجاه الرحلة — ESP32 يقراها لما يعاد تشغيله عشان ما يختلف عن التطبيق
    private func mirrorStatus(_ location: StudentLocation, of studentId: String) async throws {
        var body: [String: Any] = [
            StudentStatusField.status: location.statusValue,           // home | onBus | offBus | atSchool | offSchool
            StudentStatusField.statusDay: DayFormatter.today           // حالة اليوم بس
        ]
        if let leg = location.tripLegValue { body[StudentStatusField.tripLeg] = leg }   // للراكب فقط
        try await client.send(body, to: FirebasePath.item(studentId, in: Config.Firebase.studentsPath), method: .patch)
    }
}

extension StudentLocation {
    // القيمة المحفوظة في /data/students/{id}/status (نفس قيم ESP32)
    var statusValue: String {
        switch self {
        case .home: "home"
        case .onBus: "onBus"
        case .offBus: "offBus"
        case .atSchool: "atSchool"
        case .offSchool: "offSchool"
        }
    }

    // اتجاه الرحلة للراكب (نفس القيم في ESP32)، nil لغير الراكب
    var tripLegValue: String? {
        switch self {
        case .onBus(.toSchool): "toSchool"
        case .onBus(.toHome): "toHome"
        default: nil
        }
    }
}
