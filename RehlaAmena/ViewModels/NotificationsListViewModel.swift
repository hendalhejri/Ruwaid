import Combine                                         // ObservableObject و @Published

// شاشة قائمة التنبيهات (الحالة المحلية للشاشة فقط)
@MainActor
final class NotificationsListViewModel: ObservableObject {
    @Published var showsAttentionOnly = false          // "الكل" أو "يحتاج انتباهك"
    let yesterdayEvents = MockData.yesterday           // نشاطات أمس
}
