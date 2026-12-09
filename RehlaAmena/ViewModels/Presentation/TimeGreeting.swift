import Foundation                                      // Date و Calendar و LocalizedStringResource

// التحية حسب الوقت: "صباح الخير" قبل ١٢ الظهر، و"مساء الخير" من ١٢ وبعدها — بالعربي أو الإنجليزي حسب اللغة
enum TimeGreeting {
    static let noonHour = 12                           // الساعة اللي تبدأ فيها "مساء الخير"

    static func text(for name: String, at date: Date = Date(), calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)   // الساعة بتوقيت الجوال
        return hour < noonHour
            ? L10n.tr("صباح الخير، \(name)")           // Good morning, …
            : L10n.tr("مساء الخير، \(name)")           // Good evening, …
    }
}
