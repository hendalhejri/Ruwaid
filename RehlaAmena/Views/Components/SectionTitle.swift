import SwiftUI

// عنوان قسم صغير (اليوم، أمس...)
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.bold())
            .foregroundStyle(Color.textSecondary)
            .padding(.top, 8)
    }
}
