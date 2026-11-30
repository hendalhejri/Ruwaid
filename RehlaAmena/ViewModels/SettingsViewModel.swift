import Combine                                         // ObservableObject و @Published

// إعدادات ولي الأمر
@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var tripAlertsEnabled = true            // تنبيهات الرحلة
    @Published var delayAlertsEnabled = true           // تنبيهات التأخير
    @Published var soundEnabled = false                // صوت التنبيهات
}
