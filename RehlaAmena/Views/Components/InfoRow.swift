import SwiftUI

// صف معلومة: أيقونة + عنوان + قيمة
struct InfoRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.footnote.bold())
                .foregroundStyle(Color.brandPrimary)
                .frame(width: 32, height: 32)
                .background(Color.brandLight, in: RoundedRectangle(cornerRadius: 10))
            Text(LocalizedStringKey(label))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .foregroundStyle(Color.textSecondary)
            Spacer()
            Text(value)
                .bold()
        }
        .font(.subheadline)
        .padding(.vertical, 10)
    }
}
