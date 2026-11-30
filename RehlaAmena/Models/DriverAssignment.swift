// نتيجة تحديد حافلة السائق اليوم
enum DriverAssignment: Equatable {
    case primary(busId: String)                            // سائقها الأساسي وما فيه بديل اليوم
    case substitute(busId: String, from: String, until: String)   // مكلّف كبديل لهذي الحافلة في هالفترة
    case replacedBySubstitute(busId: String, until: String) // سائقها الأساسي، بس فيه بديل مكلّف لين تاريخ
    case unassigned                                        // ما له حافلة فعّالة اليوم

    // الحافلة اللي يشتغل عليها الحين — nil = ما يشوف أي طلاب أو تنبيهات
    var activeBusId: String? {
        switch self {
        case .primary(let busId), .substitute(let busId, _, _): busId
        case .replacedBySubstitute, .unassigned: nil
        }
    }
}
