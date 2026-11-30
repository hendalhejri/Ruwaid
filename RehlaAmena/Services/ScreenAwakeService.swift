import UIKit                                           // UIApplication موجود هنا

// يمنع الشاشة من الإطفاء — وضع "أثناء الاستخدام" يوقف الـ GPS لو قفلت الشاشة
protocol ScreenAwakeControlling {
    func setKeepsScreenAwake(_ keepsAwake: Bool)       // true = الشاشة تبقى شغالة
}

struct ScreenAwakeService: ScreenAwakeControlling {
    func setKeepsScreenAwake(_ keepsAwake: Bool) {
        UIApplication.shared.isIdleTimerDisabled = keepsAwake   // نوقف أو نرجّع مؤقت الإطفاء التلقائي
    }
}
