// باص من باصات المدرسة
struct Bus: Identifiable {
    var id: String { busId }                           // ثابت بين التحديثات (مو UUID جديد كل مرة)
    let number: String                                 // رقم الباص
    let leader: String                                 // اسم قائد المركبة
    let area: String                                   // الحي
    let onBoard: Int                                   // عدد الطلاب الراكبين
    let total: Int                                     // إجمالي طلاب الباص
    let progress: Double                               // نسبة التقدم من 0 إلى 1
    let eta: String                                    // وقت الوصول المتوقع
    let needsAttention: Bool                           // هل يحتاج انتباه؟ (فيه تنبيه اليوم)
    let busId: String                                  // مفتاح الحافلة في /data/buses
}
