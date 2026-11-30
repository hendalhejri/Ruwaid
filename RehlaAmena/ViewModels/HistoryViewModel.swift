import Combine                                         // ObservableObject و @Published

// سجل الرحلات
@MainActor
final class HistoryViewModel: ObservableObject {
    enum Period { case week, month }                   // الفترة المختارة

    @Published var selectedPeriod: Period = .week      // هذا الأسبوع افتراضيًا
    let summary = MockData.historySummary              // الملخص
    let days = MockData.history                        // الأيام
}
