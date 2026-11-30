import SwiftUI

// دخول المدرسة
struct SchoolLoginView: View {
    let onDone: () -> Void
    @StateObject private var viewModel = SchoolLoginViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                LoginHeader(icon: "graduationcap.fill", iconColor: .white, title: "دخول المدرسة", subtitle: "لإدارة المدرسة والمشرفين", iconBackground: .brandPrimary)
                LoginField(title: "رمز المدرسة") {
                    TextField("RYD-1024", text: $viewModel.schoolCode)
                }
                LoginField(title: "البريد الإلكتروني") {
                    TextField("admin@school.edu.sa", text: $viewModel.email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                }
                LoginField(title: "كلمة المرور") {
                    SecureField("••••••••", text: $viewModel.password)
                }
                PrimaryButton(title: "تسجيل الدخول", action: onDone)
                Text("حسابات المدرسة تُنشأ من قبل إدارة النظام")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(24)
        }
        .background(Color.appBackground)
    }
}

#Preview {
    NavigationStack { SchoolLoginView(onDone: {}) }.previewEnvironment()
}
