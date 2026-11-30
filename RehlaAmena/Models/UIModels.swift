// نوع الحساب
enum UserRole {
    case parent                                        // ولي أمر
    case school                                        // المدرسة
    case driver                                        // سائق الحافلة
}

// خطوة من خطوات رحلة الطالب في بطاقة الحالة
struct TripStepInfo: Identifiable {
    let number: Int                                    // رقم الخطوة
    let title: String                                  // عنوانها
    let time: String                                   // الوقت أو حالة الانتظار
    let isDone: Bool                                   // خلصت؟

    var id: Int { number }                             // الرقم يكفي كمعرّف لأنه ما يتكرر
}
