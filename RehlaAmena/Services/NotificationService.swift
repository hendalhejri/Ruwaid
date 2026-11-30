import Foundation                                      // الأنواع الأساسية
import UserNotifications                               // مكتبة أبل للتنبيهات

// كل اللي يحتاجه التطبيق من التنبيهات — لما ننتقل لـ Push نكتب تنفيذ ثاني لنفس الـ protocol
protocol NotificationSending {
    func requestAuthorization() async throws -> Bool   // يطلب الإذن؛ true لو وافق المستخدم
    func send(_ notification: AppNotification) async throws   // يعرض التنبيه
}

// المرحلة الحالية: تنبيهات محلية من الجهاز نفسه (بدون خادم وبدون حساب Developer)
final class LocalNotificationService: NotificationSending {
    private let center: UNUserNotificationCenter       // مركز التنبيهات في iOS

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func requestAuthorization() async throws -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])   // تنبيه + صوت + رقم على الأيقونة
        } catch {
            throw NotificationServiceError.authorizationFailed(underlying: error)
        }
    }

    func send(_ notification: AppNotification) async throws {
        let request = UNNotificationRequest(identifier: notification.id,          // نفس المعرّف = ما يتكرر
                                            content: makeContent(for: notification),
                                            trigger: nil)                          // nil = يطلع فورًا
        do {
            try await center.add(request)
        } catch {
            throw NotificationServiceError.deliveryFailed(underlying: error)
        }
    }

    // AppNotification → محتوى iOS
    private func makeContent(for notification: AppNotification) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = notification.title                                        // العنوان
        content.body = notification.body                                          // النص
        content.sound = .default                                                  // صوت التنبيه
        content.interruptionLevel = notification.isUrgent ? .timeSensitive : .active   // العاجل يتخطى ملخص التنبيهات
        return content
    }
}

// يخلي التنبيه يطلع كبانر حتى والتطبيق مفتوح (بدونه iOS يخفيه)
final class NotificationPresentationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresentationDelegate()   // نسخة وحدة لأن UNUserNotificationCenter يحفظ الـ delegate كمرجع ضعيف

    // يُنادى مرة وحدة عند تشغيل التطبيق
    func install(on center: UNUserNotificationCenter = .current()) {
        center.delegate = self
    }

    // iOS يسأل: وش أسوي بالتنبيه والتطبيق قدام المستخدم؟
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]                       // بانر + يبقى في مركز التنبيهات + صوت
    }
}
