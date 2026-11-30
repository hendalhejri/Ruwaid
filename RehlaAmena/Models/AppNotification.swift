// تنبيه جاهز للعرض — ما يعرف إذا بيطلع محلي أو Push
struct AppNotification {
    let id: String                                     // معرّف فريد (مفتاح الحدث) عشان ما يتكرر
    let title: String                                  // العنوان
    let body: String                                   // النص
    let isUrgent: Bool                                 // عاجل = أولوية عالية (.timeSensitive)
}
