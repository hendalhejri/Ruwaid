import SwiftUI

// نقطة صغيرة قبل نص الحالة
struct StatusLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 7))  // النقطة صغيرة
            configuration.title                        // النص
        }
    }
}
