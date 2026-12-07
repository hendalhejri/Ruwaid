import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// دخول السائق بالرمز: لازم يقبل الأرقام العربية والفارسية مو بس الإنجليزية
@MainActor
final class DriverLoginViewModelTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var viewModel: DriverLoginViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        client.responses["/data/drivers.json"] = Fixture.driversJSON   // driver_1 رمزه "1001"
        viewModel = DriverLoginViewModel(driverDirectory: FirebaseDriverService(client: client))
    }

    // "١٠٠١" رقم عربي لنفس الرمز 1001 — لازم يدخل السائق driver_1
    func testArabicIndicDriverCodeLogsInDriver1001() async {
        viewModel.driverCode = "١٠٠١"
        let driverId = await withCheckedContinuation { continuation in
            viewModel.logIn { id in continuation.resume(returning: id) }
        }
        XCTAssertEqual(driverId, "driver_1")
    }
}
