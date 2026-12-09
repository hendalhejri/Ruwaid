import Foundation                                      // components(separatedBy:)

// يبني بطاقة "يحتاج انتباهك" من حدث حقيقي — مشترك بين ولي الأمر والمدرسة
enum UrgentAlertFactory {

    // ولي الأمر: باسم طفله الأول وبتصريف جنسه
    static func parentAlert(for type: TripEventType, child: StudentProfile, lateMinutes: Int? = nil) -> AttentionAlert {
        let firstName = child.displayName.components(separatedBy: " ").first ?? child.displayName   // الاسم حسب اللغة
        return AttentionAlert(icon: type.simulatorIcon,
                              title: type.notificationMessage(childName: firstName, isFemale: child.isFemale, lateMinutes: lateMinutes),
                              detail: detail(for: type),
                              actionTitle: L10n.tr("اتصل بقائد المركبة"),   // مترجم حسب لغة التطبيق
                              action: .callLeader,
                              kind: .important)
    }

    // المدرسة: الاسم الكامل والحافلة
    static func schoolAlert(for type: TripEventType, student: StudentProfile?, busLabel: String, lateMinutes: Int? = nil) -> AttentionAlert {
        let name = student?.displayName ?? L10n.tr("طالب غير معروف (حساس الوزن)")     // التصعيد بسبب وزن بدون طالب معروف
        return AttentionAlert(icon: type.simulatorIcon,
                              title: type.notificationMessage(childName: name, isFemale: student?.isFemale ?? false, lateMinutes: lateMinutes),
                              detail: L10n.tr("حافلة \(busLabel) · \(detail(for: type))"),   // مترجم حسب لغة التطبيق
                              actionTitle: L10n.tr("اتصل بقائد المركبة"),   // مترجم حسب لغة التطبيق
                              action: .callLeader,
                              kind: type.isLateResolution ? .safe : type.isUrgent ? .important : .warning)   // الوصول المتأخر أخضر
    }

    private static func detail(for type: TripEventType) -> String {
        switch type {
        case .childLeftOnBusEscalated: L10n.tr("مرّت المهلة ولم يتحقق السائق من الحافلة")   // مترجم حسب لغة التطبيق
        case .missedSchoolEntry: L10n.tr("مرّت المهلة بدون مرور من بوابة المدرسة")   // مترجم حسب لغة التطبيق
        case .missedBusBoarding: L10n.tr("مرّت المهلة بدون مرور من باب الباص")   // مترجم حسب لغة التطبيق
        case .anomaly: L10n.tr("مرور لا يناسب حالة الطالب — لم تتغير حالته")   // مترجم حسب لغة التطبيق
        case .childLeftOnBus: L10n.tr("رُصد بعد نهاية الرحلة")   // مترجم حسب لغة التطبيق
        case .busApproaching: L10n.tr("الحافلة قريبة")   // مترجم حسب لغة التطبيق
        case .lateSchoolEntry: L10n.tr("✅ تم حل تنبيه «لم يدخل المدرسة»")   // مترجم حسب لغة التطبيق
        case .lateBusBoarding: L10n.tr("✅ تم حل تنبيه «لم يركب الباص»")   // مترجم حسب لغة التطبيق
        }
    }
}
