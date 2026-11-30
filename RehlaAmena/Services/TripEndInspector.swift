import Foundation                                      // الأنواع الأساسية

// لما السائق ينهي الرحلة: مين لازم ينكتب له childLeftOnBus — نفس القاعدة في ESP32
// المقاعد بدون تخصيص: الحساس يقيس مجموع الوزن بس، فما يعرف مين جالس
struct TripEndInspector {
    let occupiedThresholdKg: Double                    // فوق هذا الوزن = فيه أحد

    init(occupiedThresholdKg: Double = Config.Seats.occupiedThresholdKg) {
        self.occupiedThresholdKg = occupiedThresholdKg
    }

    // الطلاب اللي حالتهم onBus، ولو ما فيه أحد بس فيه وزن → "unknown"
    func studentsToReport(busStudentIds: Set<String>, passes: [IdentifiedCheckpointPass], seatWeightKg: Double) -> [String] {
        let resolver = StudentLocationResolver()
        let stillOnBus = busStudentIds
            .filter { resolver.timeline(of: $0, passes: passes, day: DayFormatter.today).location.isOnBus }
            .sorted()
        if !stillOnBus.isEmpty { return stillOnBus }                          // طلاب معروفين
        return seatWeightKg >= occupiedThresholdKg ? [CheckpointAlertPolicy.unknownStudentId] : []   // وزن بدون هوية
    }
}
