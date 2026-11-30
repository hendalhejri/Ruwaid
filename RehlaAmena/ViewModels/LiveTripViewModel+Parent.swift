import Foundation                                      // الأنواع الأساسية

// حالة /trip للوحة المدرسة وموقع الباص للخريطة (بيانات الأطفال والتنبيهات صارت في FamilyViewModel)
extension LiveTripViewModel {

    // MARK: - الحالة

    // حالة الطالب الحالية (الأولوية: غياب ← وصول ← جلوس ← ركوب)
    var studentStatus: StudentStatus {
        if trip.absent == true { return .absent }
        if trip.arrived { return .arrived }
        if trip.seated { return .seated }
        if trip.boarded { return .boarded }
        return .notBoarded
    }

    // MARK: - الخريطة

    // موقع الباص من GPS، ولو ما وصلت قراءة نستخدم موقع تجريبي
    var busCoordinate: Coordinate {
        guard let latitude = trip.lat, let longitude = trip.lng else { return MockData.fallbackBusCoordinate }
        return Coordinate(latitude: latitude, longitude: longitude)
    }
}
