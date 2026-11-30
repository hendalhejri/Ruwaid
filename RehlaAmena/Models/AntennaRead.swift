import Foundation                                      // TimeInterval

// هوائي UHF في نقطة التفتيش — كل نقطة فيها هوائيين
enum AntennaPosition {
    case outer                                         // خارجي (خارج الباب)
    case inner                                         // داخلي (داخل الباب)
}

// قراءة بطاقة طالب من هوائي
struct AntennaRead {
    let studentId: String                              // صاحب البطاقة
    let antenna: AntennaPosition                       // أي هوائي قرأها
    let time: TimeInterval                             // وقت القراءة بالثواني
}

// مرور مكتمل استُنتج اتجاهه من ترتيب الهوائيين
struct DetectedPass: Equatable {
    let studentId: String                              // الطالب
    let direction: PassDirection                       // in = خارجي ثم داخلي، out = العكس
    let time: TimeInterval                             // وقت القراءة الثانية
}
