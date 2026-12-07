import Combine                                         // ObservableObject و @Published

// دخول ولي الأمر برقم الجوال
@MainActor
final class ParentLoginViewModel: ObservableObject {
    @Published var phone = "" {                        // الرقم المكتوب
        didSet {
            let normalized = phone.normalizedDigits     // أي رقم عربي أو فارسي يكتبه ولي الأمر يتحول لإنجليزي فور الكتابة
            if normalized != phone { phone = normalized }
        }
    }
    @Published var isShowingCode = false               // ننتقل لشاشة الرمز؟

    func requestCode() { isShowingCode = true }
}
