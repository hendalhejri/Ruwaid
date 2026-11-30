import Foundation                                      // الأنواع الأساسية

// موقع الباص للخريطة من /trip (بيانات الأطفال والتنبيهات صارت في FamilyViewModel ونقاط التفتيش)
extension LiveTripViewModel {

    // MARK: - الخريطة

    // موقع الباص من GPS، ولو ما وصلت قراءة نستخدم موقع تجريبي
    var busCoordinate: Coordinate {
        guard let latitude = trip.lat, let longitude = trip.lng else { return MockData.fallbackBusCoordinate }
        return Coordinate(latitude: latitude, longitude: longitude)
    }
}
