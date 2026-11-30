// أكواد التنبيه اللي يرسلها ESP32 في حقل alert
enum SensorAlertCode: String {
    case seatNotConfirmed = "seat_not_confirmed"               // ركب ولم يتأكد جلوسه
    case seatOccupiedAfterTrip = "seat_occupied_after_trip"    // المقعد مشغول بعد نهاية الرحلة
}
