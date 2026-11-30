// نصوص الحالات وأنواعها — منطق عرض، فمكانه طبقة الـ ViewModels مو الـ Models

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
