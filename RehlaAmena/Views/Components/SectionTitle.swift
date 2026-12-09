import SwiftUI

// عنوان قسم صغير (اليوم، أمس...)
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(LocalizedStringKey(text))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
            .font(.subheadline.bold())
            .foregroundStyle(Color.textSecondary)
            .padding(.top, 8)
    }
}
