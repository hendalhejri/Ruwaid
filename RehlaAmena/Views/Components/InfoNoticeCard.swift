import SwiftUI

// ملاحظة معلوماتية بخلفية كحلية فاتحة (مثل "لا توجد حافلة مسندة لك اليوم") — كانت مكررة في ٣ شاشات
struct InfoNoticeCard: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "info.circle.fill")
            .font(.subheadline.bold())
            .foregroundStyle(Color.brandPrimary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.brandLight, in: RoundedRectangle(cornerRadius: 16))
    }
}
