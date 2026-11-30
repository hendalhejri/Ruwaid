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
            TripEventType.childLeftOnBus.notificationMessage(childName: studentName)   // نفس نص ولي الأمر
        case .absence:
            "\(studentName) غائب \(absenceDayText)"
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
        }
    }

    var iconName: String {
        switch kind {
        case .childLeftOnBus: "exclamationmark.triangle.fill"
        case .absence: "person.crop.circle.badge.xmark"
        }
    }

    var eventKind: EventKind {
        switch kind {
        case .childLeftOnBus: .important                // أحمر
        case .absence: .warning                         // برتقالي
        }
    }

    var timeText: String {
        occurredAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(.arabic))   // مثل ٦:٤٢ ص
    }

    // نفس نموذج صف النشاط عند ولي الأمر، عشان نعيد استخدام EventRow
    var asTripEvent: TripEvent {
        TripEvent(icon: iconName, title: message, detail: detail, time: timeText, kind: eventKind)
    }
}
