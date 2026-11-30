// حالة الحافلة الحية في /busState/{busId} — يكتبها ESP32
struct BusState: Decodable {
    let seatWeightKg: Double?                          // مجموع الوزن على المقاعد الحين (ما فيه مقعد مخصص لأحد)
}
