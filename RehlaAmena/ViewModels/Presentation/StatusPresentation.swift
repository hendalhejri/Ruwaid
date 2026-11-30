// نصوص الحالات وأنواعها — منطق عرض، فمكانه طبقة الـ ViewModels مو الـ Models

extension StudentStatus {
    // نص حالة الطالب في قوائم المدرسة
    var title: String {
        switch self {
        case .seated: "جالس في المقعد"
        case .boarded: "ركب، بانتظار تأكيد الجلوس"
        case .notBoarded: "لم يركب بعد"
        case .absent: "غائب بإبلاغ مسبق"
        case .arrived: "وصل المدرسة"
        }
    }

    // نوعها (يحدد اللون)
    var kind: EventKind {
        switch self {
        case .seated, .arrived: .safe
        case .boarded, .notBoarded: .warning
        case .absent: .info
        }
    }
}

extension LiveTrip {
    // نص الحالة لولي الأمر
    var statusTitle: String {
        if absent == true { return "غائبة اليوم" }
        if arrived { return "وصلت المدرسة" }
        if seated { return "في الباص" }
        if boarded { return "بانتظار تأكيد الجلوس" }
        return "لم تركب بعد"
    }

    // نوعها (يحدد اللون)
    var statusKind: EventKind {
        if absent == true { return .info }
        if arrived || seated { return .safe }
        if boarded { return .warning }
        return .info
    }
}

extension TripStatus {
    // أيقونة الرحلة في السجل
    var iconName: String {
        switch self {
        case .done: "checkmark"
        case .pending: "timer"
        case .absent: "xmark"
        }
    }

    var isDone: Bool { self == .done }                 // للألوان في الواجهة
}

extension Bus {
    var hasArrived: Bool { progress >= 1 }             // التقدم ١ = وصل
}
