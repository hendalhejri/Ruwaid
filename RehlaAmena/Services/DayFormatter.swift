import Foundation                                      // DateFormatter و Calendar

// تواريخ الأيام بصيغة Firebase (yyyy-MM-dd) — للغياب وتكليف السائق البديل
enum DayFormatter {
    private static let storageFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)                  // ميلادي دائمًا (مو هجري حسب إعداد الجوال)
        formatter.locale = Locale(identifier: Config.Absences.dateLocaleIdentifier)   // أرقام إنجليزية ثابتة
        formatter.timeZone = .current                                          // اليوم حسب توقيت الجوال
        formatter.dateFormat = Config.Absences.dateFormat                      // yyyy-MM-dd
        return formatter
    }()

    static func string(from date: Date) -> String {
        storageFormatter.string(from: date)
    }

    static var today: String { string(from: Date()) }                         // تاريخ اليوم

    // تاريخ بعد عدد أيام (غداً = 1)
    static func string(daysFromToday days: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
        return string(from: date)
    }

    // "2026-12-07" → "٧ ديسمبر" للعرض؛ لو الصيغة غلط نعرض النص كما هو
    static func displayText(for day: String) -> String {
        guard let date = storageFormatter.date(from: day) else { return day }
        return date.formatted(.dateTime.day().month(.wide).locale(.arabic))
    }
}
