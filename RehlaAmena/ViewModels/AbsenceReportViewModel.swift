import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// الإبلاغ عن غياب
@MainActor
final class AbsenceReportViewModel: ObservableObject {
    enum Day { case today, tomorrow }                  // متى

    let tripOptions = ["الذهاب والعودة", "الذهاب فقط", "العودة فقط"]   // الخيارات
    @Published var selectedChildId: String?            // الطفل الغائب (لو عند ولي الأمر أكثر من طفل)
    @Published var selectedDay: Day = .today           // اليوم افتراضيًا
    @Published var selectedTrip = "الذهاب والعودة"     // أول خيار افتراضيًا
    @Published var reason = ""                         // السبب (اختياري)
    @Published var isShowingConfirmation = false       // تنبيه "تم إرسال البلاغ"
    @Published private(set) var confirmationMessage = ""   // نص التأكيد باسم الطفل اللي انبلّغ عنه

    // preselectedChildId: لو فتحنا البلاغ من ملف طفل معيّن
    init(preselectedChildId: String? = nil) {
        selectedChildId = preselectedChildId
    }

    func isSelected(_ option: String) -> Bool { selectedTrip == option }
    func isLastOption(_ option: String) -> Bool { option == tripOptions.last }   // عشان ما نحط فاصل بعد آخر خيار
    func select(_ option: String) { selectedTrip = option }

    // الطفل المختار، أو الأول لو ما اختار ولي الأمر
    func selectedChild(from children: [Child]) -> Child? {
        children.first { $0.id == selectedChildId } ?? children.first
    }

    func isSelectedChild(_ child: Child, among children: [Child]) -> Bool {
        selectedChild(from: children)?.id == child.id
    }

    func selectChild(_ child: Child) { selectedChildId = child.id }

    // يوم الغياب بصيغة /absences: اليوم أو غداً
    var selectedDate: String {
        switch selectedDay {
        case .today: DayFormatter.today
        case .tomorrow: DayFormatter.string(daysFromToday: 1)
        }
    }

    // يرسل البلاغ للطفل المختار عن طريق بيانات العائلة المشتركة (عشان الحالة تتغير في كل الشاشات)
    func submit(using family: FamilyViewModel) {
        guard let child = selectedChild(from: family.childCards) else { return }
        Task {
            await family.reportAbsence(childId: child.id, tripName: selectedTrip, reason: reason, date: selectedDate)
            confirmationMessage = L10n.tr("أبلغنا المدرسة وقائد المركبة بغياب \(child.name)")   // مترجم حسب لغة التطبيق
            isShowingConfirmation = true                   // نفس السلوك القديم: يظهر التأكيد بعد المحاولة
        }
    }
}
