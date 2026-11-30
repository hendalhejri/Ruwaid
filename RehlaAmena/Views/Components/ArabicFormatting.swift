import Foundation                                      // Locale و Date

// العربية للتواريخ والأرقام
extension Locale {
    static let arabic = Locale(identifier: "ar_SA@numbers=arab")   // أرقام عربية مثل ١٢٣
}

extension Int {
    var arabic: String { formatted(.number.locale(.arabic)) }      // 12 → ١٢
}

extension Date {
    // مثل: الثلاثاء ٤ نوفمبر (كانت مكررة في شاشتين)
    var arabicFullDay: String {
        formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.arabic))
    }
}
