import SwiftUI

// دخول السائق برمزه (نفس ستايل دخول المدرسة)
struct DriverLoginView: View {
    let onDone: (String) -> Void                       // رمز السائق بعد التحقق
    @StateObject private var viewModel = DriverLoginViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                LoginHeader(icon: "steeringwheel", iconColor: .white, title: "دخول السائق", subtitle: "أدخل رمز السائق المسجّل لدى المدرسة", iconBackground: .brandPrimary)
                VStack(alignment: .leading, spacing: 6) {
                    LoginField(title: "رمز السائق") {
                        TextField("1001", text: $viewModel.driverCode)
                            .keyboardType(.numberPad)                  // الرموز أرقام
                            .autocorrectionDisabled()                  // بدون تصحيح تلقائي
                    }
                    #if DEBUG
                    Text(viewModel.debugCodesHint)                     // نسخة التطوير فقط — ما يظهر في نسخة المتجر
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                    #endif
                }
                PrimaryButton(title: "تسجيل الدخول") { viewModel.logIn(onSuccess: onDone) }
                    .disabled(!viewModel.canSubmit)
                    .opacity(viewModel.canSubmit ? 1 : 0.5)            // باهت وقت التحقق
                if viewModel.isWorking { ProgressView() }
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Color.danger)
                        .multilineTextAlignment(.center)
                }
                Text("حسابات السائقين تُنشأ من قبل إدارة المدرسة")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(24)
        }
        .background(Color.appBackground)
    }
}

#Preview {
    NavigationStack { DriverLoginView(onDone: { _ in }) }.previewEnvironment()
}
