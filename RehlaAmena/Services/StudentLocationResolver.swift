import Foundation                                      // Date

// انتقال مسموح في الجدول
struct AllowedTransition: Equatable {
    let from: StudentLocation                          // المكان قبل
    let checkpoint: CheckpointKind                     // النقطة
    let direction: PassDirection                       // الاتجاه
    let to: StudentLocation                            // المكان بعد
}

// يستنتج مكان الطالب من سلسلة مروره اليوم — منطق بحت بدون شبكة
// كل يوم يبدأ والطالب home، وبس الانتقالات الستة في الجدول تغيّر مكانه؛ أي مرور ثاني = قراءة غير متوقعة (anomaly)
struct StudentLocationResolver {

    // ⚠️ جدول الانتقالات الوحيد — لازم يطابق جدول TRANSITIONS في ESP32/Wokwi/sketch.ino حرفيًا
    // (لو عدّلتي هنا عدّلي هناك، والاختبار CheckpointLogicTests.testTransitionTableCoversEveryCell يتأكد من كل خانة)
    static let transitions: [AllowedTransition] = [
        // ذهاب
        AllowedTransition(from: .home, checkpoint: .busDoor, direction: .in, to: .onBus),            // ركب من البيت
        AllowedTransition(from: .onBus, checkpoint: .busDoor, direction: .out, to: .offBus),         // نزل عند المدرسة
        AllowedTransition(from: .offBus, checkpoint: .schoolGate, direction: .in, to: .atSchool),    // دخل المدرسة
        // عودة
        AllowedTransition(from: .atSchool, checkpoint: .schoolGate, direction: .out, to: .offSchool),   // طلع من المدرسة
        AllowedTransition(from: .offSchool, checkpoint: .busDoor, direction: .in, to: .onBusReturn),    // ركب للعودة
        AllowedTransition(from: .onBusReturn, checkpoint: .busDoor, direction: .out, to: .home)         // وصل البيت
    ]

    // الانتقال المسموح من مكان معيّن عند نقطة واتجاه — nil = ما يناسب الحالة (anomaly)
    // مثال: offBus + busDoor in = nil، لازم يدخل المدرسة أول
    func nextLocation(from location: StudentLocation, checkpoint: CheckpointKind, direction: PassDirection) -> StudentLocation? {
        Self.transitions.first { $0.from == location && $0.checkpoint == checkpoint && $0.direction == direction }?.to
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
