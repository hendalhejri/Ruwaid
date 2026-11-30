import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// قواعد تحديد حافلة السائق: أساسي / بديل فعّال / بديل منتهي / بدون حافلة
@MainActor
final class BusAssignmentResolverTests: XCTestCase {
    private let resolver = BusAssignmentResolver()     // المنطق تحت الاختبار
    private let today = "2026-11-30"                   // تاريخ ثابت عشان النتائج ما تتغير مع الأيام

    // حافلة بسائق أساسي وبديل اختياري
    private func bus(primary: String, substitute: SubstituteAssignment? = nil) -> BusProfile {
        BusProfile(number: nil, plate: nil, schoolId: nil, schoolName: nil, primaryDriverId: primary,
                   studentCount: nil, substitute: substitute ?? SubstituteAssignment(driverId: "", from: "", to: ""))
    }

    private var normalBuses: [String: BusProfile] {
        ["bus_1": bus(primary: "driver_1"), "bus_2": bus(primary: "driver_2")]
    }

    // حافلة ١ مع بديل في فترة معيّنة
    private func busesWithSubstitute(from: String, to: String) -> [String: BusProfile] {
        var buses = normalBuses
        buses["bus_1"] = bus(primary: "driver_1", substitute: SubstituteAssignment(driverId: "driver_4", from: from, to: to))
        return buses
    }

    func testPrimaryDriverWithoutSubstituteGetsOwnBus() {
        XCTAssertEqual(resolver.assignment(forDriver: "driver_1", buses: normalBuses, today: today), .primary(busId: "bus_1"))
    }

    func testEmptySubstituteStringsMeanNoSubstitute() {
        // Firebase يحفظ "ما فيه بديل" كنصوص فاضية — لازم ما تُعتبر تكليف
        XCTAssertEqual(resolver.assignment(forDriver: "driver_4", buses: normalBuses, today: today), .unassigned)
    }

    func testActiveSubstituteGetsOnlyThatBus() {
        let buses = busesWithSubstitute(from: "2026-11-30", to: "2026-12-06")
        XCTAssertEqual(resolver.assignment(forDriver: "driver_4", buses: buses, today: today),
                       .substitute(busId: "bus_1", from: "2026-11-30", until: "2026-12-06"))
    }

    func testPrimaryDriverIsReplacedWhileSubstituteIsActive() {
        let buses = busesWithSubstitute(from: "2026-11-29", to: "2026-12-06")
        let assignment = resolver.assignment(forDriver: "driver_1", buses: buses, today: today)
        XCTAssertEqual(assignment, .replacedBySubstitute(busId: "bus_1", until: "2026-12-06"))
        XCTAssertNil(assignment.activeBusId, "السائق الأساسي المستبدل ما يشوف أي حافلة")
    }

    func testExpiredSubstituteReturnsBusToPrimaryDriver() {
        let buses = busesWithSubstitute(from: "2026-11-20", to: "2026-11-29")   // انتهى أمس
        XCTAssertEqual(resolver.assignment(forDriver: "driver_1", buses: buses, today: today), .primary(busId: "bus_1"))
        XCTAssertEqual(resolver.assignment(forDriver: "driver_4", buses: buses, today: today), .unassigned)
    }

    func testFutureSubstituteIsNotActiveYet() {
        let buses = busesWithSubstitute(from: "2026-12-01", to: "2026-12-07")   // يبدأ بكرة
        XCTAssertEqual(resolver.assignment(forDriver: "driver_1", buses: buses, today: today), .primary(busId: "bus_1"))
        XCTAssertEqual(resolver.assignment(forDriver: "driver_4", buses: buses, today: today), .unassigned)
    }

    func testSingleDaySubstituteIsActiveOnThatDay() {
        let buses = busesWithSubstitute(from: today, to: today)                 // يوم واحد: from = to
        XCTAssertEqual(resolver.assignment(forDriver: "driver_4", buses: buses, today: today),
                       .substitute(busId: "bus_1", from: today, until: today))
    }

    func testOtherPrimaryDriversAreUnaffected() {
        let buses = busesWithSubstitute(from: "2026-11-30", to: "2026-12-06")
        XCTAssertEqual(resolver.assignment(forDriver: "driver_2", buses: buses, today: today), .primary(busId: "bus_2"))
    }

    func testDriverWithoutAnyBusIsUnassigned() {
        XCTAssertEqual(resolver.assignment(forDriver: "driver_99", buses: normalBuses, today: today), .unassigned)
    }
}
