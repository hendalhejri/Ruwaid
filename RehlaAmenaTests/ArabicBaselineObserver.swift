import XCTest                                         // XCTestObservation
@testable import RehlaAmena

// يبدأ كل اختبار بالعربي مهما كانت اللغة المحفوظة في المحاكي (مثلًا لو انفتح التطبيق بالإنجليزي قبل الاختبارات)
// الاختبارات اللي تجرّب الإنجليزي تغيّر اللغة داخلها بس — هذا يضمن إن الباقي ما يتأثر
// مسجّل كـ NSPrincipalClass لحزمة الاختبارات (INFOPLIST_KEY_NSPrincipalClass في إعدادات RehlaAmenaTests)
@objc(ArabicBaselineObserver)
final class ArabicBaselineObserver: NSObject, XCTestObservation {
    override init() {
        super.init()                                   // XCTest ينشئه مرة وحدة لما تنحمّل حزمة الاختبارات
        XCTestObservationCenter.shared.addTestObserver(self)   // نسمع لبداية كل اختبار
    }

    // قبل كل اختبار: اللغة عربي (نفس الافتراضي في التطبيق)
    func testCaseWillStart(_ testCase: XCTestCase) {
        MainActor.assumeIsolated {                     // الاختبارات تشتغل على الـ main thread
            UserDefaults.standard.set(AppLanguage.ar.rawValue, forKey: AppLanguage.storageKey)   // "appLanguage" = "ar"
        }
    }
}
