import SwiftUI

// الزر الأساسي
struct PrimaryButton: View {
    let title: String                                  // نص الزر
    let action: () -> Void                             // وش يسوي

    var body: some View {
        Button(action: action) {
            Text(LocalizedStringKey(title))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)                       // كامل العرض
                .background(Color.brandPrimary, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
