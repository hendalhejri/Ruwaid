import SwiftUI

// رقم مع وصفه في شريط الملخص
struct SummaryItem: View {
    let value: String                                  // الرقم
    let label: String                                  // الوصف
    let color: Color                                   // لون الرقم

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(color)
            Text(LocalizedStringKey(label))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)                    // كل عنصر ياخذ نفس المساحة
    }
}
