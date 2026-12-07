import Foundation                                      // Date

// نصوص ثابتة لتنبيهات السائق
enum DriverAlertText {
    static let unknownStudentName = "طالب"             // لو الحدث لطالب مو في قائمتي (نادر)
}

extension DriverAlert {
    // نص التنبيه — نفس النص في الإشعار وفي السجل
    var message: String {
        switch kind {
        case .childLeftOnBus:
            TripEventType.childLeftOnBus.notificationMessage(childName: studentName, isFemale: isFemale)   // نفس نص ولي الأمر، بتصريف جنس الطفل
        case .absence:
            "\(studentName) غائب \(absenceDayText)"
        case .anomaly:
            "قراءة غير متوقعة لـ \(studentName) عند \(checkpoint?.displayName ?? "نقطة التفتيش")"
        }
    }

    // "اليوم" أو "غداً" أو "يوم 2026-12-01"
    private var absenceDayText: String {
        guard let absenceDate else { return "" }
        if absenceDate == DayFormatter.today { return "اليوم" }
        if absenceDate == DayFormatter.string(daysFromToday: 1) { return "غداً" }
        return "يوم \(absenceDate)"
    }

    var detail: String {
        switch kind {
        case .childLeftOnBus: "تحقق من المقاعد فورًا"
        case .absence: "بلاغ من ولي الأمر — لا تتوقف عند البيت"
        case .anomaly: "مرور لا يناسب حالة الطالب — لم تتغير حالته"
        }
    }

    var iconName: String {
        switch kind {
        case .childLeftOnBus: "exclamationmark.triangle.fill"
        case .absence: "person.crop.circle.badge.xmark"
        case .anomaly: "questionmark.circle.fill"
        }
    }

    var eventKind: EventKind {
        switch kind {
        case .childLeftOnBus: .important                // أحمر
        case .absence: .warning                         // برتقالي
        case .anomaly: .warning
        }
    }

    var timeText: String {
        occurredAt.arabicShortTime                     // مثل ٦:٤٢ ص
    }

    // نفس نموذج صف النشاط عند ولي الأمر، عشان نعيد استخدام EventRow
    var asTripEvent: TripEvent {
        TripEvent(icon: iconName, title: message, detail: detail, time: timeText, kind: eventKind)
    }
}
