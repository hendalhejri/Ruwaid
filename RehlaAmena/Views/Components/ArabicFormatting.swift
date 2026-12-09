import Foundation                                      // Locale و Date

// تواريخ وأرقام الواجهة حسب لغة التطبيق
extension Locale {
    // العربي: أرقام عربية مثل ١٢٣ (نفس القديم) — الإنجليزي: أرقام إنجليزية مثل 123
    static var arabic: Locale { AppLanguage.current.locale }
}

extension Int {
    var arabic: String { formatted(.number.locale(.arabic)) }      // 12 → ١٢
}

extension Date {
    // مثل: ٦:٤٢ ص (كانت مكتوبة داخل تنبيهات السائق، وصارت مشتركة مع ولي الأمر)
    var arabicShortTime: String {
        formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(.arabic))
    }

    // مثل: الثلاثاء ٤ نوفمبر (كانت مكررة في شاشتين)
    var arabicFullDay: String {
        formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.arabic))
    }
}
