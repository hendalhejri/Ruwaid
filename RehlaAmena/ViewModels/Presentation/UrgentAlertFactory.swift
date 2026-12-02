import Foundation                                      // components(separatedBy:)

// يبني بطاقة "يحتاج انتباهك" من حدث حقيقي — مشترك بين ولي الأمر والمدرسة
enum UrgentAlertFactory {

    // ولي الأمر: باسم طفله الأول وبتصريف جنسه
    static func parentAlert(for type: TripEventType, child: StudentProfile, lateMinutes: Int? = nil) -> AttentionAlert {
        let firstName = child.name.components(separatedBy: " ").first ?? child.name
        return AttentionAlert(icon: type.simulatorIcon,
                              title: type.notificationMessage(childName: firstName, isFemale: child.isFemale, lateMinutes: lateMinutes),
                              detail: detail(for: type),
                              actionTitle: "اتصل بقائد المركبة",
                              action: .callLeader,
                              kind: .important)
    }

    // المدرسة: الاسم الكامل والحافلة
    static func schoolAlert(for type: TripEventType, student: StudentProfile?, busLabel: String, lateMinutes: Int? = nil) -> AttentionAlert {
        let name = student?.name ?? "طالب غير معروف (حساس الوزن)"     // التصعيد بسبب وزن بدون طالب معروف
        return AttentionAlert(icon: type.simulatorIcon,
                              title: type.notificationMessage(childName: name, isFemale: student?.isFemale ?? false, lateMinutes: lateMinutes),
                              detail: "حافلة \(busLabel) · \(detail(for: type))",
                              actionTitle: "اتصل بقائد المركبة",
                              action: .callLeader,
                              kind: type.isLateResolution ? .safe : type.isUrgent ? .important : .warning)   // الوصول المتأخر أخضر
    }

    private static func detail(for type: TripEventType) -> String {
        switch type {
        case .childLeftOnBusEscalated: "مرّت المهلة ولم يتحقق السائق من الحافلة"
        case .missedSchoolEntry: "مرّت المهلة بدون مرور من بوابة المدرسة"
        case .missedBusBoarding: "مرّت المهلة بدون مرور من باب الباص"
        case .anomaly: "مرور لا يناسب حالة الطالب — لم تتغير حالته"
        case .childLeftOnBus: "رُصد بعد نهاية الرحلة"
        case .busApproaching: "الحافلة قريبة"
        case .lateSchoolEntry: "✅ تم حل تنبيه «لم يدخل المدرسة»"
        case .lateBusBoarding: "✅ تم حل تنبيه «لم يركب الباص»"
        }
    }
}
