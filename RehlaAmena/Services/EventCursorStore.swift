import Foundation                                      // UserDefaults

// يحفظ وقت آخر حدث شفناه عشان ما نكرر نفس التنبيه حتى لو انقفل التطبيق
protocol EventCursorStoring: AnyObject {
    var lastSeenTimestamp: Double? { get set }         // nil = أول تشغيل، ما شفنا ولا حدث
}

// التنفيذ فوق UserDefaults (تخزين بسيط داخل الجهاز)
final class UserDefaultsEventCursorStore: EventCursorStoring {
    private let defaults: UserDefaults                 // مكان الحفظ
    private let key: String                            // اسم المفتاح

    init(key: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.key = key
    }

    var lastSeenTimestamp: Double? {
        get { defaults.object(forKey: key) as? Double }   // object بدل double عشان نفرّق بين "صفر" و"ما فيه قيمة"
        set { defaults.set(newValue, forKey: key) }       // nil يمسح القيمة
    }
}
