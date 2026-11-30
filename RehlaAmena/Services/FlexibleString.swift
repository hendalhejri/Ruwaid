// يقرأ قيمة من Firebase كنص سواء انحفظت نص "1001" أو رقم 1001
// (لوحة Firebase تحفظ الأرقام كأرقام، فما نقدر نضمن النوع)
struct FlexibleString: Decodable {
    let value: String                                  // القيمة كنص دائمًا

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = Self.attempt(String.self, from: container) {
            value = text                                               // "1001"
        } else if let integer = Self.attempt(Int.self, from: container) {
            value = String(integer)                                    // 1001
        } else {
            value = String(try container.decode(Double.self))          // آخر محاولة؛ لو فشلت يرمي الخطأ الحقيقي
        }
    }

    // تجربة نوع واحد — الفشل هنا متوقع (نجرب الأنواع بالترتيب) مو خطأ نسكته
    private static func attempt<Value: Decodable>(_ type: Value.Type, from container: SingleValueDecodingContainer) -> Value? {
        do {
            return try container.decode(type)
        } catch {
            return nil
        }
    }
}
