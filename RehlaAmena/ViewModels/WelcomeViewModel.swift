import Combine                                         // ObservableObject و @Published

// شاشة الترحيب: اختيار نوع الحساب
@MainActor
final class WelcomeViewModel: ObservableObject {
    @Published var selectedRole: UserRole = .parent    // ولي الأمر مختار افتراضيًا
    @Published var isShowingLogin = false              // ننتقل لشاشة الدخول؟

    func select(_ role: UserRole) { selectedRole = role }
    func continueToLogin() { isShowingLogin = true }
    func isSelected(_ role: UserRole) -> Bool { selectedRole == role }
}
