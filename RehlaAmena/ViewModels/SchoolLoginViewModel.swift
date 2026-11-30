import Combine                                         // ObservableObject و @Published

// دخول المدرسة
@MainActor
final class SchoolLoginViewModel: ObservableObject {
    @Published var schoolCode = ""                     // رمز المدرسة
    @Published var email = ""                          // البريد
    @Published var password = ""                       // كلمة المرور
}
