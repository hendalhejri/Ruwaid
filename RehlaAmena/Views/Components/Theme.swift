import SwiftUI                                         // Color و View

// ألوان التطبيق، نفس Color Variables في سكتش
extension Color {
    static let brandPrimary = Color(hex: 0x1E3A5F)     // الكحلي الأساسي
    static let brandLight = Color(hex: 0xE8EEF6)       // خلفية فاتحة للكحلي
    static let safe = Color(hex: 0x2E9E6B)             // أخضر: كل شي تمام
    static let safeLight = Color(hex: 0xE3F4EC)        // خلفية الأخضر
    static let warning = Color(hex: 0xE8962E)          // برتقالي: انتباه
    static let warningLight = Color(hex: 0xFDF1E1)     // خلفية البرتقالي
    static let danger = Color(hex: 0xD64545)           // أحمر: مهم
    static let dangerLight = Color(hex: 0xFBE7E7)      // خلفية الأحمر
    static let appBackground = Color(hex: 0xF4F6F9)    // خلفية الشاشات
    static let textPrimary = Color(hex: 0x1B2430)      // النص الأساسي
    static let textSecondary = Color(hex: 0x6B7785)    // النص الثانوي
    static let borderDefault = Color(hex: 0xE3E7ED)    // الحدود
    static let busYellow = Color(hex: 0xFFC531)        // أصفر الباص

    // لون من رقم hex مثل 0x1E3A5F
    init(hex: UInt) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,     // أول بايتين: الأحمر
            green: Double((hex >> 8) & 0xFF) / 255,    // الوسط: الأخضر
            blue: Double(hex & 0xFF) / 255             // الأخير: الأزرق
        )
    }
}

// بطاقة بيضاء بزوايا دائرية
extension View {
    func cardStyle(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)                                          // مسافة داخلية
            .frame(maxWidth: .infinity, alignment: .leading)           // كامل العرض
            .background(.white, in: RoundedRectangle(cornerRadius: 18)) // خلفية بيضاء دائرية
    }
}

// ألوان كل نوع نشاط
extension EventKind {
    var color: Color {
        switch self {
        case .info: .brandPrimary
        case .safe: .safe
        case .warning: .warning
        case .important: .danger
        }
    }

    var lightColor: Color {
        switch self {
        case .info: .brandLight
        case .safe: .safeLight
        case .warning: .warningLight
        case .important: .dangerLight
        }
    }
}
