import Foundation                                      // LocalizedStringResource لـ L10n.tr (الترجمة)

// نصوص أنواع الأحداث — منطق عرض، فمكانه هنا مو في الـ Model

extension TripEventType {
    // نص التنبيه (isFemale لتصريف الفعل، lateMinutes لتنبيهات الوصول المتأخر)
    func notificationMessage(childName: String, isFemale: Bool = false, lateMinutes: Int? = nil) -> String {
        let words = GenderedWords(isFemale: isFemale)
        return switch self {
        case .childLeftOnBus: L10n.tr("⚠️ تنبيه عاجل: \(childName) \(words.stillOnBus) داخل الحافلة بعد انتهاء الرحلة")   // مترجم حسب لغة التطبيق
        case .busApproaching: L10n.tr("الحافلة على بعد دقائق من محطتك")   // مترجم حسب لغة التطبيق
        case .childLeftOnBusEscalated: L10n.tr("🚨 تصعيد: \(childName) \(words.stillOnBus) داخل الحافلة ولم يتحقق السائق")   // مترجم حسب لغة التطبيق
        case .anomaly: L10n.tr("قراءة غير متوقعة لـ \(childName)")   // مترجم حسب لغة التطبيق
        case .missedSchoolEntry: L10n.tr("\(words.gotOff) \(childName) من الباص ولم \(words.enterVerb) المدرسة")   // مترجم حسب لغة التطبيق
        case .missedBusBoarding: L10n.tr("\(words.left) \(childName) من المدرسة ولم \(words.boardVerb) الباص")   // مترجم حسب لغة التطبيق
        case .lateSchoolEntry: L10n.tr("✅ \(words.arrived) \(childName) المدرسة (\(words.late) \(Self.minutesText(lateMinutes ?? 1)))")   // مترجم حسب لغة التطبيق
        case .lateBusBoarding: L10n.tr("✅ \(words.boarded) \(childName) باص العودة (\(words.late) \(Self.minutesText(lateMinutes ?? 1)))")   // مترجم حسب لغة التطبيق
        }
    }

    // ١ → دقيقة ، ٢ → دقيقتين ، ٣-١٠ → ٣ دقائق ، ١١+ → ١١ دقيقة
    static func minutesText(_ minutes: Int) -> String {
        switch minutes {
        case ...1: L10n.tr("دقيقة")   // مترجم حسب لغة التطبيق
        case 2: L10n.tr("دقيقتين")   // مترجم حسب لغة التطبيق
        case 3...10: L10n.tr("\(minutes.arabic) دقائق")   // مترجم حسب لغة التطبيق
        default: L10n.tr("\(minutes.arabic) دقيقة")   // مترجم حسب لغة التطبيق
        }
    }

    // يحتاج تصرّف فوري (.timeSensitive)
    var isUrgent: Bool {
        switch self {
        case .childLeftOnBus, .childLeftOnBusEscalated, .missedSchoolEntry, .missedBusBoarding: true
        case .busApproaching, .anomaly, .lateSchoolEntry, .lateBusBoarding: false   // الوصول المتأخر خبر مطمئن
        }
    }

    // أيقونة النوع (بطاقات التنبيهات وصفوف النشاط)
    var simulatorIcon: String {
        switch self {
        case .childLeftOnBus: "exclamationmark.triangle.fill"
        case .busApproaching: "bus.fill"
        case .childLeftOnBusEscalated: "exclamationmark.octagon.fill"
        case .anomaly: "questionmark.circle.fill"
        case .missedSchoolEntry: "figure.walk.departure"
        case .missedBusBoarding: "figure.walk.arrival"
        case .lateSchoolEntry, .lateBusBoarding: "checkmark.circle.fill"
        }
    }
}
