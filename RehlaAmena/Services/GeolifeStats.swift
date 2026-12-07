import Foundation                                      // Bundle و JSONDecoder

// نتائج scripts/analyze_geolife.py (٣٤ رحلة باص حقيقية من Geolife) — مصدر كل قيم Config.Geolife
struct GeolifeStats: Decodable {
    struct SpeedStats: Decodable { let mean: Double; let median: Double }
    struct DurationStats: Decodable { let mean: Double; let median: Double; let p90: Double }
    struct StopTimeStats: Decodable { let mean: Double; let median: Double }

    let tripCount: Int
    let speedKmh: SpeedStats
    let durationMin: DurationStats
    let stopTimeMin: StopTimeStats

    enum CodingKeys: String, CodingKey {
        case tripCount = "trip_count"
        case speedKmh = "speed_kmh"
        case durationMin = "duration_min"
        case stopTimeMin = "stop_time_min"
    }

    // يحمّل geolife_stats.json من حزمة التطبيق مرة وحدة؛ nil لو الملف ناقص أو تالف (Config.Geolife يرجع للقيم الاحتياطية حينها)
    static let loaded: GeolifeStats? = {
        guard let url = Bundle.main.url(forResource: "geolife_stats", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(GeolifeStats.self, from: data)
    }()
}
