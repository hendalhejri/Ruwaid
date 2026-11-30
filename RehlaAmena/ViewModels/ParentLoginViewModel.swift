import Combine                                         // ObservableObject و @Published

// دخول ولي الأمر برقم الجوال
@MainActor
final class ParentLoginViewModel: ObservableObject {
    @Published var phone = ""                          // الرقم المكتوب
    @Published var isShowingCode = false               // ننتقل لشاشة الرمز؟

    func requestCode() { isShowingCode = true }
}
