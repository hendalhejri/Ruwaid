import SwiftUI

// شاشة التنبيه العاجل بالأحمر: طفل ما زال داخل الحافلة
struct ChildLeftOnBusAlertView: View {
    let alert: DriverAlert
    let verificationMessage: String?                   // لو الحساس للحين يقيس وزن
    let isVerifying: Bool                              // نعطّل الزر وقت التحقق
    let onVerify: () -> Void                           // "تحققت من الحافلة"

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
            Text("لو ما تحققت خلال المهلة، ينرسل التنبيه للمدرسة وولي الأمر")
                .font(.footnote)
                .opacity(0.75)
            Spacer()
            if let verificationMessage {
                Label(verificationMessage, systemImage: "scalemass.fill")      // الحساس للحين يقيس وزن
                    .font(.subheadline.bold())
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
            }
            Button(action: onVerify) {
                Text(isVerifying ? L10n.tr("جاري التحقق…") : L10n.tr("تحققت من الحافلة"))   // مترجم حسب لغة التطبيق
                    .font(.headline)
                    .foregroundStyle(Color.danger)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
            }
            .disabled(isVerifying)
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.danger.ignoresSafeArea())
    }
}

#Preview {
    ChildLeftOnBusAlertView(alert: DriverAlert(id: "preview", kind: .childLeftOnBus, studentName: "سلمان", occurredAt: .now, absenceDate: nil),
                            verificationMessage: nil, isVerifying: false, onVerify: {})
        .previewEnvironment()
}
