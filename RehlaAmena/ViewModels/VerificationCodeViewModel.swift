import Combine                                         // ObservableObject و @Published

// رمز التحقق
@MainActor
final class VerificationCodeViewModel: ObservableObject {
    private static let placeholderPhone = "55 123 4567"   // يظهر لو ما كتب رقم

    let phone: String                                  // الرقم من الشاشة السابقة
    @Published var code = "" {                         // الرمز المكتوب
        didSet {
            let normalized = code.normalizedDigits      // أي رقم عربي أو فارسي في رمز التحقق يتحول لإنجليزي فور الكتابة
            if normalized != code { code = normalized }
        }
    }

    init(phone: String) { self.phone = phone }

    // الرقم المعروض تحت العنوان
    var displayedPhone: String {
        "+966 \(phone.isEmpty ? Self.placeholderPhone : phone)"
    }
}
