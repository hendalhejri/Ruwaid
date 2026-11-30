import Foundation                                      // نحتاجه لـ Error

// أي مكان يحتاج يسجّل خطأ بدون ما يعرضه في الشاشة
protocol ErrorLogging {
    func log(_ error: Error, context: String)          // context: وين صار الخطأ
}

// يطبع الخطأ في الـ console حق Xcode
struct ConsoleErrorLogger: ErrorLogging {
    func log(_ error: Error, context: String) {
        print("⚠️ [\(context)] \(error.localizedDescription)")   // localizedDescription يرجّع الرسالة العربية من enum الأخطاء
    }
}
