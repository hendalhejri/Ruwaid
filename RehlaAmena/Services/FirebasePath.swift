import Foundation                                      // الأنواع الأساسية

// يركّب مسار عنصر داخل مجموعة: /data/drivers/driver_12.json (كان يتكرر في كل خدمة)
enum FirebasePath {
    static func item(_ id: String, in collectionPath: String) -> String {
        "\(collectionPath)/\(id)\(Config.Firebase.jsonSuffix)"
    }

    // حقل داخل عنصر: /data/buses/bus_1/substitute.json
    static func field(_ field: String, ofItem id: String, in collectionPath: String) -> String {
        "\(collectionPath)/\(id)/\(field)\(Config.Firebase.jsonSuffix)"
    }

    static func collection(_ collectionPath: String) -> String {
        "\(collectionPath)\(Config.Firebase.jsonSuffix)"
    }
}
