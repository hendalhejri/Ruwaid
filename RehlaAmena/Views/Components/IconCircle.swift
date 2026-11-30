import SwiftUI

// أيقونة داخل دائرة ملونة
struct IconCircle: View {
    let systemName: String                             // اسم الأيقونة
    let color: Color                                   // لونها
    let background: Color                              // لون الدائرة
    var size: CGFloat = 40                             // القطر

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))   // الأيقونة تقريبًا نص الدائرة
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(background, in: Circle())
    }
}
