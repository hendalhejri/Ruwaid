import Foundation                                      // Date

// نصوص ثابتة لتنبيهات السائق
enum DriverAlertText {
    static var unknownStudentName: String { L10n.tr("طالب") }   // لو الحدث لطالب مو في قائمتي (نادر) — مترجم حسب اللغة
}

extension DriverAlert {
    // نص التنبيه — نفس النص في الإشعار وفي السجل
    var message: String {
        switch kind {
        case .childLeftOnBus:
            TripEventType.childLeftOnBus.notificationMessage(childName: studentName, isFemale: isFemale)   // نفس نص ولي الأمر، بتصريف جنس الطفل
        case .absence:
            absenceMessage                                     // جملة كاملة حسب اليوم (تنترجم صح)
        case .anomaly:
            L10n.tr("قراءة غير متوقعة لـ \(studentName) عند \(checkpoint?.displayName ?? L10n.tr("نقطة التفتيش"))")   // مترجم حسب لغة التطبيق
        }
    }

    // "سلمان غائب اليوم" / "دانة غائبة اليوم" أو "غداً" أو "يوم 2026-12-01" — التصريف من GenderedWords (مثل ركب/ركبت)
    // وكل حالة جملة كاملة عشان الإنجليزي يطلع صح ("absent today" مو "absent Today")
    private var absenceMessage: String {
        let absent = GenderedWords(isFemale: isFemale).absent                                        // غائب / غائبة حسب جنس الطالب
        guard let absenceDate else { return L10n.tr("\(studentName) \(absent) ") }                  // بدون تاريخ (نفس القديم)
        if absenceDate == DayFormatter.today { return L10n.tr("\(studentName) \(absent) اليوم") }    // اليوم
        if absenceDate == DayFormatter.string(daysFromToday: 1) { return L10n.tr("\(studentName) \(absent) غداً") }   // بكرة
        return L10n.tr("\(studentName) \(absent) يوم \(absenceDate)")                                // يوم محدد
    }

    var detail: String {
        switch kind {
        case .childLeftOnBus: L10n.tr("تحقق من المقاعد فورًا")   // مترجم حسب لغة التطبيق
        case .absence: L10n.tr("بلاغ من ولي الأمر — لا تتوقف عند البيت")   // مترجم حسب لغة التطبيق
        case .anomaly: L10n.tr("مرور لا يناسب حالة الطالب — لم تتغير حالته")   // مترجم حسب لغة التطبيق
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
