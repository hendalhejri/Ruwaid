import Foundation                                      // نحتاجه لـ LocalizedError

// أخطاء التواصل مع Firebase — كل خطأ له رسالة عربية واضحة للمستخدم
enum TripServiceError: LocalizedError {
    case notConfigured                                 // رابط Firebase فاضي أو غلط
    case encodingFailed                                // ما قدرنا نحوّل البيانات إلى JSON
    case requestFailed(underlying: Error)              // انقطع النت أو فشل الطلب
    case unexpectedStatus(code: Int)                   // Firebase رد برقم غير 200
    case decodingFailed                                // الرد وصل بس صيغته ما تطابق LiveTrip

    // الرسالة اللي تنعرض أو تنطبع
    var errorDescription: String? {
        switch self {
        case .notConfigured:
            L10n.tr("رابط Firebase غير مضبوط في Config")   // مترجم حسب لغة التطبيق
        case .encodingFailed:
            L10n.tr("تعذّر تجهيز البيانات للإرسال")   // مترجم حسب لغة التطبيق
        case .requestFailed(let underlying):
            underlying.localizedDescription                        // رسالة النظام بلغة الجهاز (مثل: لا يوجد اتصال)
        case .unexpectedStatus(let code):
            L10n.tr("Firebase رد بـ \(code) — تأكدي من الرابط وقواعد القراءة/الكتابة")   // مترجم حسب لغة التطبيق
        case .decodingFailed:
            L10n.tr("تعذّر قراءة بيانات الرحلة من Firebase")   // مترجم حسب لغة التطبيق
        }
    }
}

// أخطاء الـ GPS
enum LocationServiceError: LocalizedError {
    case updateFailed(underlying: Error)               // النظام رجّع خطأ (مثلًا رفض الإذن)

    var errorDescription: String? {
        switch self {
        case .updateFailed(let underlying):
            underlying.localizedDescription                        // رسالة النظام بلغة الجهاز
        }
    }
}

// أخطاء قراءة ملف الرحلة
enum TripFileError: LocalizedError {
    case fileNotFound(fileName: String)                // الملف مو موجود في الـ Bundle
    case unreadable(fileName: String)                  // موجود بس ما انقرى كنص
    case emptyOrInvalid                                // ما فيه ولا سطر صحيح

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let fileName):
            L10n.tr("ما لقيت \(fileName).\(Config.TripReplay.fileExtension) — تأكدي إنه مضاف للـ Target")   // مترجم حسب لغة التطبيق
        case .unreadable(let fileName):
            L10n.tr("ما قدرت أقرأ \(fileName).\(Config.TripReplay.fileExtension)")   // مترجم حسب لغة التطبيق
        case .emptyOrInvalid:
            L10n.tr("الملف فاضي أو صيغته غلط")   // مترجم حسب لغة التطبيق
        }
    }
}

// أخطاء التنبيهات
enum NotificationServiceError: LocalizedError {
    case authorizationFailed(underlying: Error)        // النظام ما قدر يطلب الإذن
    case deliveryFailed(underlying: Error)             // النظام رفض إضافة التنبيه
    case permissionDenied                              // المستخدم رفض التنبيهات

    var errorDescription: String? {
        switch self {
        case .authorizationFailed(let underlying):
            L10n.tr("تعذّر طلب إذن التنبيهات: \(underlying.localizedDescription)")   // مترجم حسب لغة التطبيق
        case .deliveryFailed(let underlying):
            L10n.tr("تعذّر عرض التنبيه: \(underlying.localizedDescription)")   // مترجم حسب لغة التطبيق
        case .permissionDenied:
            L10n.tr("التنبيهات مقفلة — فعّليها من إعدادات الجوال ← التطبيق ← التنبيهات")   // مترجم حسب لغة التطبيق
        }
    }
}

// أخطاء دخول السائق وتحميل بياناته
enum DriverSessionError: LocalizedError {
    case driverNotFound(code: String)                  // ما فيه سائق بهذا الرمز في /data/drivers

    var errorDescription: String? {
        switch self {
        case .driverNotFound(let code):
            L10n.tr("ما لقينا سائق بالرمز \(code)")   // مترجم حسب لغة التطبيق
        }
    }
}
