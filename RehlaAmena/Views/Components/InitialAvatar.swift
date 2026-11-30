import SwiftUI

// صورة رمزية بالحرف الأول من الاسم
struct InitialAvatar: View {
    let initial: String                                // الحرف
    var size: CGFloat = 48                             // القطر
    var color: Color = .brandPrimary                   // لون الحرف
    var background: Color = .brandLight                // لون الدائرة

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(background, in: Circle())
    }
}
