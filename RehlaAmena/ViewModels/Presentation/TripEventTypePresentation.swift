// نصوص أنواع الأحداث — منطق عرض، فمكانه هنا مو في الـ Model

extension TripEventType {
    // نص التنبيه (isFemale لتصريف الفعل)
    func notificationMessage(childName: String, isFemale: Bool = false) -> String {
        let words = GenderedWords(isFemale: isFemale)
        return switch self {
        case .childLeftOnBus: "⚠️ تنبيه عاجل: \(childName) \(words.stillOnBus) داخل الحافلة بعد انتهاء الرحلة"
        case .busApproaching: "الحافلة على بعد دقائق من محطتك"
        case .childLeftOnBusEscalated: "🚨 تصعيد: \(childName) \(words.stillOnBus) داخل الحافلة ولم يتحقق السائق"
        case .anomaly: "قراءة غير متوقعة لـ \(childName)"
        case .missedSchoolEntry: "\(words.gotOff) \(childName) من الباص ولم \(words.enterVerb) المدرسة"
        case .missedBusBoarding: "\(words.left) \(childName) من المدرسة ولم \(words.boardVerb) الباص"
        }
    }

    // يحتاج تصرّف فوري (.timeSensitive)
    var isUrgent: Bool {
        switch self {
        case .childLeftOnBus, .childLeftOnBusEscalated, .missedSchoolEntry, .missedBusBoarding: true
        case .busApproaching, .anomaly: false
        }
    }

    // نص الزر في شاشة المحاكاة
    var simulatorTitle: String {
        switch self {
        case .childLeftOnBus: "طفل منسي (عاجل)"
        case .busApproaching: "الحافلة تقترب"
        case .childLeftOnBusEscalated: "تصعيد الطفل المنسي"
        case .anomaly: "قراءة غير متوقعة"
        case .missedSchoolEntry: "نزل وما دخل المدرسة"
        case .missedBusBoarding: "طلع وما ركب الباص"
        }
    }

    // أيقونة النوع
    var simulatorIcon: String {
        switch self {
        case .childLeftOnBus: "exclamationmark.triangle.fill"
        case .busApproaching: "bus.fill"
        case .childLeftOnBusEscalated: "exclamationmark.octagon.fill"
        case .anomaly: "questionmark.circle.fill"
        case .missedSchoolEntry: "figure.walk.departure"
        case .missedBusBoarding: "figure.walk.arrival"
        }
    }
}
