// غلاف يخلي عنصر تالف (نوع غير معروف أو حقل ناقص) ما يفشّل قراءة القائمة كاملة
// تستخدمه خدمة الأحداث وخدمة الغياب — هذا تجاهل مقصود لبيانات غير صالحة، مو إسكات لخطأ في الشبكة
struct Skippable<Value: Decodable>: Decodable {
    let value: Value?                                  // nil لو العنصر ما يطابق الصيغة

    init(from decoder: Decoder) throws {
        do {
            value = try Value(from: decoder)
        } catch {
            value = nil                                // نتجاوزه ونكمل باقي العناصر
        }
    }
}
