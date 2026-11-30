import Foundation                                      // Date

// يستنتج مكان الطالب من سلسلة مروره اليوم — منطق بحت بدون شبكة (نفس القاعدة مكتوبة في ESP32)
// كل يوم يبدأ والطالب home، وبس الانتقالات الستة المسموحة تغيّر مكانه؛ أي مرور ثاني = قراءة غير متوقعة
struct StudentLocationResolver {

    // الانتقال المسموح من مكان معيّن عند نقطة واتجاه — nil = ما يناسب الحالة (anomaly)
    func nextLocation(from location: StudentLocation, checkpoint: CheckpointKind, direction: PassDirection) -> StudentLocation? {
        switch (location, checkpoint, direction) {
        case (.home, .busDoor, .in): .onBus(.toSchool)                 // ركب من البيت
        case (.onBus(.toSchool), .busDoor, .out): .offBus              // نزل عند المدرسة
        case (.offBus, .schoolGate, .in): .atSchool                    // دخل المدرسة
        case (.atSchool, .schoolGate, .out): .offSchool                // طلع من المدرسة
        case (.offSchool, .busDoor, .in): .onBus(.toHome)              // ركب للعودة
        case (.onBus(.toHome), .busDoor, .out): .home                  // نزل عند البيت
        default: nil                                                   // أي شي ثاني ما يناسب مكانه
        }
    }

    // يعيد تشغيل مرور الطالب في يوم معيّن بالترتيب
    func timeline(of studentId: String, passes: [IdentifiedCheckpointPass], day: String) -> LocationTimeline {
        let todaysPasses = passes
            .filter { $0.record.studentId == studentId && dayString(of: $0.record.timestamp) == day }   // هذا الطالب، هذا اليوم
            .sorted { $0.record.timestamp < $1.record.timestamp }                                      // من الأقدم
        var location = StudentLocation.home                                                            // كل يوم يبدأ من البيت
        var transitions: [LocationTransition] = []
        var anomalies: [String] = []
        for pass in todaysPasses {
            guard let next = nextLocation(from: location, checkpoint: pass.record.checkpoint, direction: pass.record.direction) else {
                anomalies.append(pass.id)                  // ما نغيّر الحالة
                continue
            }
            transitions.append(LocationTransition(passId: pass.id, checkpoint: pass.record.checkpoint, direction: pass.record.direction,
                                                  from: location, to: next, timestamp: pass.record.timestamp))
            location = next
        }
        return LocationTimeline(location: location, transitions: transitions, anomalyPassIds: anomalies)
    }

    private func dayString(of milliseconds: Double) -> String {
        DayFormatter.string(from: Date(millisecondsSince1970: milliseconds))
    }
}
