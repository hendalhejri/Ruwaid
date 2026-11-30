import SwiftUI

// شاشة التنبيه العاجل بالأحمر: طفل ما زال داخل الحافلة
struct ChildLeftOnBusAlertView: View {
    let alert: DriverAlert
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.danger)
                .frame(width: 120, height: 120)
                .background(.white, in: Circle())
            Text("تنبيه عاجل")
                .font(.largeTitle.bold())
            Text(alert.message)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text("أوقف الحافلة وتحقق من جميع المقاعد الآن")
                .opacity(0.85)
            Spacer()
            Button(action: onDismiss) {
                Text("تم التحقق")
                    .font(.headline)
                    .foregroundStyle(Color.danger)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.danger.ignoresSafeArea())
    }
}

#Preview {
    ChildLeftOnBusAlertView(alert: DriverAlert(id: "preview", kind: .childLeftOnBus, studentName: "سارة", occurredAt: .now, absenceDate: nil), onDismiss: {})
        .previewEnvironment()
}
