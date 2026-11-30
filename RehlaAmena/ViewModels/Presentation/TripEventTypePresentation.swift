// النص العربي لكل نوع حدث — منطق عرض، فمكانه هنا مو في الـ Model

extension TripEventType {
    // نص التنبيه اللي يوصل لولي الأمر
    func notificationMessage(childName: String) -> String {
        switch self {
        case .boarded: "ركب \(childName) الحافلة"
        case .droppedAtSchool: "وصل \(childName) المدرسة"
        case .droppedAtHome: "نزل \(childName) عند البيت"
        case .childLeftOnBus: "⚠️ تنبيه عاجل: \(childName) ما زال داخل الحافلة بعد انتهاء الرحلة"
        case .busApproaching: "الحافلة على بعد دقائق من محطتك"
        case .childLeftOnBusEscalated: "🚨 تصعيد: \(childName) ما زال داخل الحافلة ولم يتحقق السائق"
        case .anomaly: "قراءة غير متوقعة لـ \(childName)"
        case .missedSchoolEntry: "نزل \(childName) من الباص ولم يدخل المدرسة"
        case .missedBusBoarding: "طلع \(childName) من المدرسة ولم يركب الباص"
        }
    }

    // العاجل يطلع بأولوية عالية (.timeSensitive)
    var isUrgent: Bool {
        switch self {
        case .childLeftOnBus, .childLeftOnBusEscalated, .missedSchoolEntry, .missedBusBoarding: true   // تحتاج تصرّف فوري
        default: false
        }
    }

    // نص الزر في شاشة المحاكاة
    var simulatorTitle: String {
        switch self {
        case .boarded: "ركب الحافلة"
        case .droppedAtSchool: "وصل المدرسة"
        case .droppedAtHome: "نزل عند البيت"
        case .childLeftOnBus: "بقي داخل الحافلة (عاجل)"
        case .busApproaching: "الحافلة تقترب"
        case .childLeftOnBusEscalated: "تصعيد الطفل المنسي"
        case .anomaly: "قراءة غير متوقعة"
        case .missedSchoolEntry: "نزل وما دخل المدرسة"
        case .missedBusBoarding: "طلع وما ركب الباص"
        }
    }

    // أيقونة الزر
    var simulatorIcon: String {
        switch self {
        case .boarded: "figure.walk.arrival"
        case .droppedAtSchool: "graduationcap.fill"
        case .droppedAtHome: "house.fill"
        case .childLeftOnBus: "exclamationmark.triangle.fill"
        case .busApproaching: "bus.fill"
        case .childLeftOnBusEscalated: "exclamationmark.octagon.fill"
        case .anomaly: "questionmark.circle.fill"
        case .missedSchoolEntry: "figure.walk.departure"
        case .missedBusBoarding: "figure.walk.arrival"
        }
    }
}
