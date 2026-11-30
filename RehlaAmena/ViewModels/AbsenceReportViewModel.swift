import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// الإبلاغ عن غياب
@MainActor
final class AbsenceReportViewModel: ObservableObject {
    enum Day { case today, tomorrow }                  // متى

    let tripOptions = ["الذهاب والعودة", "الذهاب فقط", "العودة فقط"]   // الخيارات
    @Published var selectedDay: Day = .today           // اليوم افتراضيًا
    @Published var selectedTrip = "الذهاب والعودة"     // أول خيار افتراضيًا
    @Published var reason = ""                         // السبب (اختياري)
    @Published var isShowingConfirmation = false       // تنبيه "تم إرسال البلاغ"

    let child = MockData.child                         // الطفل

    func isSelected(_ option: String) -> Bool { selectedTrip == option }
    func isLastOption(_ option: String) -> Bool { option == tripOptions.last }   // عشان ما نحط فاصل بعد آخر خيار
    func select(_ option: String) { selectedTrip = option }

    // يوم الغياب بصيغة /absences: اليوم أو غداً
    var selectedDate: String {
        switch selectedDay {
        case .today: DayFormatter.today
        case .tomorrow: DayFormatter.string(daysFromToday: 1)
        }
    }

    var confirmationMessage: String { "أبلغنا المدرسة وقائد المركبة بغياب \(child.name)" }

    // يرسل البلاغ عن طريق مصدر الرحلة المشترك (عشان الحالة تتغير في كل الشاشات)
    func submit(using session: LiveTripViewModel) {
        Task {
            await session.reportAbsence(tripName: selectedTrip, reason: reason, date: selectedDate)
            isShowingConfirmation = true                   // نفس السلوك القديم: يظهر التأكيد بعد المحاولة
        }
    }
}
