import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// التواصل مع قائد المركبة
@MainActor
final class ContactLeaderViewModel: ObservableObject {
    @Published private(set) var sentMessage: String?   // آخر رسالة انرسلت (تظهر في التنبيه)

    private let tripService: TripRemoteService         // Firebase
    private let errorLogger: ErrorLogging              // الأخطاء للـ console فقط

    // التطبيق يستخدم الخدمات الحقيقية؛ الاختبارات تقدر تمرر نسخ وهمية للـ init اللي تحت
    convenience init() {
        self.init(tripService: FirebaseTripService(), errorLogger: ConsoleErrorLogger())
    }

    init(tripService: TripRemoteService,
         errorLogger: ErrorLogging) {
        self.tripService = tripService
        self.errorLogger = errorLogger
    }

    // يربط التنبيه بوجود رسالة مرسلة؛ إغلاقه يمسحها
    var isShowingSentAlert: Bool {
        get { sentMessage != nil }
        set { if !newValue { sentMessage = nil } }
    }

    // senderName: اسم ولي الأمر الحقيقي من FamilyViewModel
    func send(_ text: String, senderName: String) {
        sentMessage = text                             // التنبيه يظهر فورًا (نفس السلوك القديم)
        Task { await deliver(text, senderName: senderName) }   // الإرسال في الخلفية
    }

    private func deliver(_ text: String, senderName: String) async {
        do {
            try await tripService.sendLeaderMessage(LeaderMessage(senderName: senderName, text: text))
        } catch {
            errorLogger.log(error, context: "رسالة القائد")   // ما نغيّر الشاشة، نطبع بس
        }
    }
}
