import SwiftUI

// بطاقة موقع الباص في الرئيسية
struct BusLocationCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("موقع الباص")
                    .font(.headline)
                Spacer()
                LiveBadge()
            }
            routeStrip
            HStack {
                Text("يصل المدرسة بعد ٨ دقائق")
                    .font(.subheadline.bold())
                Spacer()
                Text("٣٫٢ كم")
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .foregroundStyle(Color.textPrimary)
        .cardStyle(padding: 20)
    }

    // شريط بسيط من البيت للمدرسة
    private var routeStrip: some View {
        HStack(spacing: 0) {
            Image(systemName: "house.fill").foregroundStyle(Color.brandPrimary)
            Rectangle().fill(Color.brandPrimary).frame(height: 4)
            IconCircle(systemName: "bus.fill", color: .white, background: .warning, size: 36)
            Rectangle().fill(Color.brandPrimary.opacity(0.25)).frame(height: 4)
            Image(systemName: "graduationcap.fill").foregroundStyle(Color.brandPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 28)
        .background(Color.brandLight, in: RoundedRectangle(cornerRadius: 14))
    }
}
