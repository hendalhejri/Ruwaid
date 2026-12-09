import Foundation                                      // الأنواع الأساسية
import Combine                                         // ObservableObject و @Published

// دخول السائق برمزه: ندور في /data/drivers على السائق اللي code حقه يطابق الرمز
@MainActor
final class DriverLoginViewModel: ObservableObject {
    @Published var driverCode = ""                     // الرمز المكتوب (مثل 1001)
    @Published private(set) var isWorking = false      // نعطّل الزر وقت البحث
    @Published private(set) var errorMessage: String?  // يظهر بالأحمر تحت الزر

    private let driverDirectory: DriverDirectory       // /data/drivers

    convenience init() {
        self.init(driverDirectory: FirebaseDriverService())
    }

    init(driverDirectory: DriverDirectory) {
        self.driverDirectory = driverDirectory
    }

    // بدون مسافات زايدة، وأي رقم عربي/فارسي محوّل لإنجليزي، عشان يطابق الرمز المخزّن دائمًا بأرقام إنجليزية
    private var trimmedCode: String { driverCode.trimmingCharacters(in: .whitespaces).normalizedDigits }
    var canSubmit: Bool { !trimmedCode.isEmpty && !isWorking }                           // الزر مفعّل؟

    // سطر المساعدة في نسخة التطوير: "للتجربة: 1001 / 1002 / 1003"
    var debugCodesHint: String {
        L10n.tr("للتجربة: \(Config.Debug.sampleDriverCodes.map { L10n.tr(key: $0) }.joined(separator: " / "))")   // "1004 (بديل)" يترجم
    }

    // يدور على السائق؛ لو لقاه ينادي onSuccess بمفتاحه في Firebase (المسار يحمّل حافلته من busId)
    func logIn(onSuccess: @escaping (String) -> Void) {
        Task { await findDriver(onSuccess: onSuccess) }
    }

    private func findDriver(onSuccess: (String) -> Void) async {
        isWorking = true
        defer { isWorking = false }                    // يرجع false مهما صار
        let code = trimmedCode
        do {
            guard let driver = try await driverDirectory.driver(withCode: code) else {
                throw DriverSessionError.driverNotFound(code: code)
            }
            errorMessage = nil
            onSuccess(driver.id)                       // ندخل مسار السائق بمفتاحه
        } catch {
            errorMessage = error.localizedDescription  // رسالة عربية
        }
    }
}
