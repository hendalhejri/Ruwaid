import Foundation                                      // نحتاجه لـ Decodable

// نقطة توقف من /data/stops/{stopId}: اسمها للعرض، وإحداثياتها لتنبيه اقتراب الحافلة (قد تكون غائبة لمحطة قديمة بدون موقع)
struct Stop: Decodable {
    let name: String
    let lat: Double?
    let lng: Double?
    var nameEn: String? = nil                          // اسم الحي بالإنجليزي (اختياري) مثل "Al-Nada District"

    var displayName: String { L10n.display(arabic: name, english: nameEn) }   // اسم الحي المعروض حسب اللغة

    var coordinate: Coordinate? {
        guard let lat, let lng else { return nil }
        return Coordinate(latitude: lat, longitude: lng)
    }
}
