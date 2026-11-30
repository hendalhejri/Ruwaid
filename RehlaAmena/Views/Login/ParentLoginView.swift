import SwiftUI

// تسجيل دخول ولي الأمر برقم الجوال
struct ParentLoginView: View {
    let onDone: () -> Void
    @StateObject private var viewModel = ParentLoginViewModel()

    var body: some View {
        VStack(spacing: 20) {
            LoginHeader(icon: "lock.shield.fill", iconColor: .safe, title: "أهلاً بك", subtitle: "أدخل رقم جوالك وسنرسل لك رمز تحقق")
            phoneField
            PrimaryButton(title: "إرسال رمز التحقق", action: viewModel.requestCode)
            Text("استخدم الرقم المسجّل لدى المدرسة")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
            Spacer()
        }
        .padding(24)
        .background(Color.appBackground)
        .navigationDestination(isPresented: $viewModel.isShowingCode) {
            VerificationCodeView(phone: viewModel.phone, onDone: onDone)
        }
    }

    // حقل الجوال مع مفتاح الدولة
    private var phoneField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("رقم الجوال")
                .font(.subheadline.bold())
                .foregroundStyle(Color.textPrimary)             // لون ثابت في الوضعين
            HStack {
                Text("+966")
                    .font(.headline)
                    .foregroundStyle(Color.textPrimary)         // مفتاح الدولة
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.appBackground, in: RoundedRectangle(cornerRadius: 12))
                TextField("5X XXX XXXX", text: $viewModel.phone)
                    .keyboardType(.phonePad)
                    .font(.title3)
            }
            .padding(8)
            .highlightedFieldStyle()
        }
    }
}

#Preview {
    NavigationStack { ParentLoginView(onDone: {}) }.previewEnvironment()
}
