// يحدد حافلة السائق اليوم من /data/buses — منطق صلاحيات بحت بدون شبكة، فسهل نختبره
protocol BusAssignmentResolving {
    func assignment(forDriver driverId: String, buses: [String: BusProfile], today: String) -> DriverAssignment
    func activeDriverId(of bus: BusProfile, today: String) -> String?         // مين يسوق الحافلة اليوم (البديل لو فعّال)
}

struct BusAssignmentResolver: BusAssignmentResolving {

    func assignment(forDriver driverId: String, buses: [String: BusProfile], today: String) -> DriverAssignment {
        let primaryBus = buses.first { $0.value.primaryDriverId == driverId }              // حافلته الأساسية (لو له)
        let replacement = primaryBus.flatMap { activeSubstitute(of: $0.value, today: today) }   // بديل فعّال عليها؟

        // ١) السائق الأساسي وما فيه بديل اليوم → حافلته
        if let primaryBus, replacement == nil || replacement?.driverId == driverId {
            return .primary(busId: primaryBus.key)
        }
        // ٢) مكلّف كبديل لحافلة اليوم → هذي الحافلة فقط
        if let substituteBus = buses.first(where: { activeSubstitute(of: $0.value, today: today)?.driverId == driverId }),
           let assignment = substituteBus.value.substitute {
            return .substitute(busId: substituteBus.key, from: assignment.from, until: assignment.to)
        }
        // ٣) سائق أساسي بس حافلته مع بديل اليوم → ما يشوف شي، ويوصله السبب
        if let primaryBus, let replacement {
            return .replacedBySubstitute(busId: primaryBus.key, until: replacement.to)
        }
        // ٤) ما له أي حافلة فعّالة
        return .unassigned
    }

    // قائد المركبة اليوم: البديل لو تكليفه فعّال، وإلا السائق الأساسي
    func activeDriverId(of bus: BusProfile, today: String) -> String? {
        activeSubstitute(of: bus, today: today)?.driverId ?? bus.primaryDriverId
    }

    // التكليف فعّال لو فيه سائق واليوم بين from و to
    private func activeSubstitute(of bus: BusProfile, today: String) -> SubstituteAssignment? {
        guard let substitute = bus.substitute,
              !substitute.driverId.isEmpty,
              substitute.from <= today, today <= substitute.to,
              !substitute.from.isEmpty, !substitute.to.isEmpty else { return nil }
        return substitute
    }
}
