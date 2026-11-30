import SwiftUI

// رمز التحقق
struct VerificationCodeView: View {
    let onDone: () -> Void
    @StateObject private var viewModel: VerificationCodeViewModel

    // الرقم يجي من الشاشة السابقة، فننشئ الـ ViewModel هنا
    init(phone: String, onDone: @escaping () -> Void) {
        self.onDone = onDone
        _viewModel = StateObject(wrappedValue: VerificationCodeViewModel(phone: phone))
    }

    var body: some View {
        VStack(spacing: 20) {
            LoginHeader(icon: "iphone", iconColor: .safe, title: "رمز التحقق", subtitle: "أرسلنا رمزاً من ٤ أرقام إلى")
            Text(viewModel.displayedPhone)
                .font(.headline)
                .foregroundStyle(Color.textPrimary)             // لون ثابت في الوضعين
                .environment(\.layoutDirection, .leftToRight)
            TextField("••••", text: $viewModel.code)
                .keyboardType(.numberPad)
                .font(.system(size: 32, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.vertical, 14)
                .highlightedFieldStyle()
            PrimaryButton(title: "تأكيد", action: onDone)
            Text("لم يصلك الرمز؟ إعادة الإرسال بعد ٠:٤٥")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
            Spacer()
        }
        .padding(24)
        .background(Color.appBackground)
    }
}

#Preview {
    VerificationCodeView(phone: "", onDone: {}).previewEnvironment()
}
