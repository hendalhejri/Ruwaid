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
        }
    }

    // العاجل يطلع بأولوية عالية (.timeSensitive)
    var isUrgent: Bool { self == .childLeftOnBus }

    // نص الزر في شاشة المحاكاة
    var simulatorTitle: String {
        switch self {
        case .boarded: "ركب الحافلة"
        case .droppedAtSchool: "وصل المدرسة"
        case .droppedAtHome: "نزل عند البيت"
        case .childLeftOnBus: "بقي داخل الحافلة (عاجل)"
        case .busApproaching: "الحافلة تقترب"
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
        }
    }
}
