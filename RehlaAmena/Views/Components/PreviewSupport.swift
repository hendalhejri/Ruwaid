import SwiftUI

// إعداد موحّد للمعاينات في Xcode (بدل تكرار نفس السطور في كل ملف)
extension View {
    func previewEnvironment() -> some View {
        self
            .environmentObject(LiveTripViewModel())            // مصدر الرحلة المشترك
            .environmentObject(FamilyViewModel())              // أطفال ولي الأمر
            .environmentObject(SchoolAlertsViewModel())        // تنبيهات المدرسة
            .environment(\.layoutDirection, .rightToLeft)      // من اليمين لليسار
            .environment(\.locale, .arabic)                    // عربي
    }
}
