import Foundation                                      // نحتاجه لـ URL و TimeInterval

// كل الثوابت في مكان واحد — ما فيه رقم أو نص "سحري" داخل المنطق
enum Config {

    // إعدادات Firebase Realtime Database
    enum Firebase {
        // رابط قاعدة البيانات؛ لو تركناه فاضي يشتغل التطبيق بالبيانات التجريبية
        static let baseURL = "https://safe-daily-journey-default-rtdb.asia-southeast1.firebasedatabase.app"
        static let tripPath = "/trip.json"             // حالة الرحلة: يقرأها ولي الأمر ويكتب فيها الباص
        static let absencesPath = "/absences.json"     // بلاغات الغياب
        static let messagesPath = "/messages.json"     // رسائل ولي الأمر لقائد المركبة
        static let eventsPath = "/events.json"         // أحداث الرحلة (ركب، وصل، نزل...) اللي تولّد التنبيهات
        static let studentsPath = "/data/students"     // بيانات الطلاب: /data/students/{studentId}.json
        static let driversPath = "/data/drivers"       // بيانات السائقين: /data/drivers/{driverId}.json
        static let busesPath = "/data/buses"           // بيانات الحافلات: /data/buses/{busId}.json
        static let parentsPath = "/data/parents"       // بيانات أولياء الأمور: /data/parents/{parentId}.json
        static let stopsPath = "/data/stops"           // نقاط التوقف: /data/stops/{stopId} فيها name, lat, lng
        static let schoolsPath = "/data/schools"       // المدارس: /data/schools/{schoolId} فيها name
        static let checkpointsPath = "/checkpoints.json"   // مرور الطلاب عند نقاط التفتيش
        static let busStatePath = "/busState"          // حالة الحافلة الحية: /busState/{busId}.json (وزن المقاعد)
        static let busStateCollectionPath = "/busState.json"   // كل الحافلات (للمسح في بدء يوم جديد)
        static let eventsCollectionPath = "/events"    // لمسارات حدث محدد: /events/{id}.json
        static let jsonSuffix = ".json"                // كل مسار في REST API لازم ينتهي بـ .json
        static let serverTimestamp = [".sv": "timestamp"]  // Firebase يحط وقت الخادم بالملي ثانية بدل هذي القيمة

        static var isConfigured: Bool { !baseURL.isEmpty }   // هل فيه رابط مضبوط؟
    }

    // إعدادات طلبات HTTP
    enum HTTP {
        static let successStatusCode = 200             // Firebase يرد 200 لما ينجح الطلب
        static let preconditionFailedStatusCode = 412  // الكتابة المشروطة فشلت = المسار موجود من قبل
        static let ifMatchHeader = "if-match"          // ترويسة الكتابة المشروطة
        static let nullETag = "null_etag"              // "اكتب بس لو المسار فاضي"
        static let contentTypeHeader = "Content-Type"  // اسم الترويسة اللي توضح نوع المحتوى
        static let jsonContentType = "application/json" // نوع المحتوى: JSON
    }

    // تحديث حالة الرحلة من Firebase
    enum Polling {
        static let tripRefreshInterval: Duration = .seconds(3)   // نقرأ الحالة كل ٣ ثواني
        static let eventsRefreshInterval: Duration = .seconds(3) // نفحص الأحداث الجديدة كل ٣ ثواني
        static let driverRefreshInterval: Duration = .seconds(3) // السائق يفحص الغياب والأحداث كل ٣ ثواني
    }

    // وضع الباص (الجوال يرسل موقعه الحقيقي)
    enum BusMode {
        static let minimumSendInterval: TimeInterval = 3   // أقل مدة بين إرسالين (ثواني) عشان ما نغرق Firebase
        static let distanceFilterMeters: Double = 5        // ما نستقبل موقع جديد إلا لو تحرك الجوال ٥ أمتار
        static let locationSource = "bus-gps"              // علامة إن الموقع من باص حي
        static let coordinateFormat = "%.5f , %.5f"        // عرض الإحداثيات بخمس خانات عشرية
    }

    // إعادة تشغيل رحلة حقيقية من ملف CSV
    enum TripReplay {
        static let fileName = "demo_bus_trip"              // اسم ملف الرحلة داخل التطبيق
        static let fileExtension = "csv"                   // امتداده
        static let csvColumnCount = 3                      // كل سطر: time,lat,lng
        static let sendInterval: TimeInterval = 2          // نرسل نقطة كل ثانيتين تقريبًا (بتوقيت العرض)
        static let defaultSpeedMultiplier: Double = 5      // التسريع الافتراضي ×5
        static let speedMultiplierOptions: [Double] = [1, 5, 20]   // ×1 ≈ ٢٤ دقيقة، ×5 ≈ ٥ دقايق، ×20 ≈ دقيقة وربع
        static let minimumStepDelay: TimeInterval = 0.05   // أقل انتظار بين نقطتين
        static let maximumStepDelay: TimeInterval = 5      // أكثر انتظار، عشان ما تعلق الرحلة لو فيه فجوة كبيرة
        static let replaySource = "geolife-replay"         // علامة إن هذي رحلة معادة مو باص حي
        static let speedRoundingFactor: Double = 10        // نقرّب السرعة لخانة عشرية وحدة
        static let geolifeTitle = "رحلة باص حقيقية — GeoLife (بكين)"   // اختيار المسار الافتراضي
        static let geolifeCredit = "بيانات Geolife — Microsoft Research" // مصدر المسار الافتراضي

        static let defaultSelectedRouteId = "riyadh"         // المسار المختار أول ما تنفتح شاشة الإعادة (الرياض)

        // المسار الثاني: تسجيل GPS حقيقي بسيارة في الرياض (Resources/riyadh_trip.csv، ٤٩٥ نقطة، ~٩ دقايق، ~٤.٣ كم)
        // للعرض بس: المسار يتبدّل، أما إحصائيات السرعة والتأخير (Config.Geolife) تبقى من رحلات GeoLife الـ ٣٤
        enum Riyadh {
            static let fileName = "riyadh_trip"                    // اسم الملف داخل التطبيق
            static let replaySource = "riyadh-replay"              // قيمة /trip/source وقت هذا المسار
            static let title = "مسار مسجّل في الرياض (سيارة)"      // نص الاختيار
            static let credit = "تسجيل GPS حقيقي بسيارة في الرياض" // سطر المصدر
            static let parentStopId = "stop_01"                    // محطة دانة (parent_01، bus_1) — في GeoLife عند ثلثين المسار
            static let parentStopRouteFraction = 0.70              // مكانها على مسار الرياض: ٧٠٪ من طوله
            static let parentStopLat = 24.786721                   // إحداثية نقطة الـ ٧٠٪ (محسوبة من الملف بالمسافة التراكمية)
            static let parentStopLng = 46.708088                   // ويتأكد منها اختبار RiyadhRouteTests
        }
    }

    // نقاط التفتيش والمهل
    enum Checkpoints {
        static let recentFetchLimit = 300                  // آخر ٣٠٠ مرور (يكفي يوم كامل لعدة حافلات)
        static let directionWindow: TimeInterval = 4       // الهوائي الثاني لازم يقرأ خلال ٤ ثواني
        #if DEBUG
        // مهل قصيرة للعرض والتجربة
        static let escalationTimeout: TimeInterval = 50          // ٥٠ ثانية بدل دقيقتين
        static let missedEntryTimeout: TimeInterval = 50         // ٥٠ ثانية بدل ١٠ دقائق
        static let missedBoardingTimeout: TimeInterval = 50      // ٥٠ ثانية بدل ١٠ دقائق
        #else
        static let escalationTimeout: TimeInterval = 2 * 60      // دقيقتين للسائق قبل التصعيد
        static let missedEntryTimeout: TimeInterval = 10 * 60    // ١٠ دقائق بعد النزول بدون دخول المدرسة
        static let missedBoardingTimeout: TimeInterval = 10 * 60 // ١٠ دقائق بعد الخروج بدون ركوب الباص
        #endif
    }

    // حساسات المقاعد (بدون مقعد مخصص لأحد)
    enum Seats {
        static let occupiedThresholdKg = 10.0              // فوق ١٠ كجم على المقاعد = فيه أحد
    }

    // أحداث الرحلة والتنبيهات المحلية
    enum Events {
        static let recentFetchLimit = 50                   // نقرأ آخر ٥٠ حدث فقط في كل فحص (ما نحمّل التاريخ كامل)
        static let orderByKeyValue = "\"$key\""            // ترتيب بالمفتاح: ما يحتاج .indexOn في قواعد Firebase
        static let parentCursorKey = "events.lastSeenTimestamp"        // آخر حدث شافه ولي الأمر (نفس المفتاح القديم عشان ما يتكرر شي)
        static let parentCheckpointCursorKey = "checkpoints.parent.lastSeenTimestamp"   // آخر مرور شافه ولي الأمر
        static let driverCursorKey = "events.driver.lastSeenTimestamp" // آخر حدث شافه السائق (منفصل عن ولي الأمر على نفس الجهاز)
    }

    // بلاغات الغياب
    enum Absences {
        static let recentFetchLimit = 100                  // نقرأ آخر ١٠٠ بلاغ في كل فحص
        static let driverCursorKey = "absences.driver.lastSeenTimestamp"   // آخر بلاغ شافه السائق
        static let dateFormat = "yyyy-MM-dd"               // صيغة حقل date مثل 2026-11-29
        static let dateLocaleIdentifier = "en_US_POSIX"    // أرقام إنجليزية ثابتة مهما كانت لغة الجوال
    }

    enum Notifications {
        static let title = "رحلة آمنة"                     // عنوان كل تنبيه (اسم التطبيق)
    }

    // نصوص شاشة الترحيب (اختيار نوع الحساب)
    enum Welcome {
        static let appName = "رويد"                        // اسم التطبيق الظاهر (نفس CFBundleDisplayName)
        static let subtitle = "رحلة آمنة من الباب إلى الباب"  // الوصف تحت اسم التطبيق
    }

    // قيم تظهر في نسخة التطوير (DEBUG) فقط
    enum Debug {
        static let sampleDriverCodes = ["1001", "1002", "1003", "1004 (بديل)"]   // رموز السائقين التجريبية (1004 = البديل)
    }

    // السائق البديل
    enum Substitute {
        static let oneDayLength = 0                        // يوم واحد: من اليوم إلى اليوم
        static let oneWeekLength = 6                       // أسبوع: من اليوم إلى بعد ٦ أيام
    }

    // تحويل الوحدات
    enum Units {
        static let kmhPerMeterPerSecond = 3.6              // م/ث × 3.6 = كم/س
        static let millisecondsPerSecond = 1000.0          // أوقات Firebase بالملي ثانية
    }

    // حدود العرض في الشاشات
    enum Display {
        static let homeRecentEventsLimit = 2               // كم نشاط يظهر في الرئيسية
        static let notificationsTodayAlertsLimit = 1       // كم تنبيه يظهر في قسم "اليوم"
        static let driverHomeAlertsLimit = 3               // كم تنبيه يظهر في رئيسية السائق
    }

    // روابط الاتصال
    enum Contact {
        static let phoneCallScheme = "tel:"                // يفتح الاتصال
        static let smsScheme = "sms:"                      // يفتح الرسائل
    }

    // إحصاءات ٣٤ رحلة باص حقيقية من بيانات Geolife (مايكروسوفت) بعد استبعاد رحلات الطرق السريعة
    // المصدر: scripts/analyze_geolife.py → Resources/geolife_stats.json (مفصّل في ARCHITECTURE.md § استخدام بيانات Kaggle)
    // كل قيمة تُقرأ من الملف وقت التشغيل؛ الرقم بعد ?? قيمة احتياطية لو الملف ناقص (نفس رقم الملف الحالي)
    enum Geolife {
        // مصدره: Geolife — متوسط سرعة الحافلة الحقيقية (كم/س) — يُستخدم في حساب الوقت المتوقع للوصول (ETA)
        static var averageSpeedKmh: Double { GeolifeStats.loaded?.speedKmh.mean ?? 12.70 }
        // مصدره: Geolife — وسيط سرعة الحافلة (كم/س)
        static var medianSpeedKmh: Double { GeolifeStats.loaded?.speedKmh.median ?? 10.94 }
        // مصدره: Geolife — النسبة المئوية ٩٠ لمدة الرحلة بالدقائق؛ تجاوزها = تنبيه "الحافلة متأخرة"
        static var p90DurationMinutes: Double { GeolifeStats.loaded?.durationMin.p90 ?? 230.74 }
        // مصدره: Geolife — متوسط وقت توقف الحافلة أثناء الرحلة بالدقائق
        static var averageStopTimeMinutes: Double { GeolifeStats.loaded?.stopTimeMin.mean ?? 54.29 }
    }

    // تنبيه اقتراب الحافلة من نقطة توقف الطالب — نصف قطر ثابت من متطلبات الميزة (مو مشتق من بيانات Geolife)
    enum Proximity {
        static let approachRadiusMeters: Double = 500
    }
}

// أسماء حقول /trip في Firebase — نفس أسماء خصائص LiveTrip
enum TripField {
    static let lat = "lat"                                 // خط العرض
    static let lng = "lng"                                 // خط الطول
    static let speedKmh = "speedKmh"                       // السرعة كم/س
    static let updatedAt = "updatedAt"                     // وقت آخر تحديث ISO8601
    static let source = "source"                           // مصدر الموقع
    static let elapsedTripMinutes = "elapsedTripMinutes"   // الوقت من بداية الرحلة بالدقائق
    static let routeId = "routeId"                         // مسار الإعادة (geolife / riyadh) — يمسح لما يرسل باص حي
}

// أسماء حقول الحدث في /events/{eventId}
enum TripEventField {
    static let type = "type"                               // نوع الحدث (TripEventType)
    static let studentId = "studentId"                     // الطالب
    static let busId = "busId"                             // الحافلة
    static let stopId = "stopId"                           // المحطة
    static let timestamp = "timestamp"                     // وقت الحدث بالملي ثانية منذ ١٩٧٠
}

// أسماء حقول المرور في /checkpoints/{autoId}
enum CheckpointField {
    static let studentId = "studentId"                     // الطالب
    static let checkpoint = "checkpoint"                   // busDoor | schoolGate
    static let direction = "direction"                     // in | out
    static let busId = "busId"                             // الحافلة
    static let schoolId = "schoolId"                       // المدرسة
    static let timestamp = "timestamp"                     // وقت الخادم بالملي ثانية
}

// حقول إضافية في /events (فوق TripEventField)
enum ExtraEventField {
    static let checkpoint = "checkpoint"                   // النقطة (للقراءة غير المتوقعة)
    static let causeEventId = "causeEventId"               // الحدث الأصلي (للتصعيد والمهل)
    static let resolvedAt = "resolvedAt"                   // متى انحل التنبيه (السائق تحقق، أو الطالب وصل متأخر)
    static let lateMinutes = "lateMinutes"                 // دقائق التأخير في تنبيه الوصول المتأخر
}

// حالة الطالب في /data/students/{id}
enum StudentStatusField {
    static let status = "status"                           // مكان الطالب (نسخة للعرض و ESP32)
    static let statusDay = "statusDay"                     // يوم الحالة yyyy-MM-dd — حالة يوم قديم = البيت (نفس قاعدة التطبيق)
}

// حالة الحافلة في /busState/{busId}
enum BusStateField {
    static let seatWeightKg = "seatWeightKg"               // مجموع وزن المقاعد
}

// أسماء حقول بلاغ الغياب في /absences/{absenceId}
enum AbsenceField {
    static let studentId = "studentId"                     // الطالب الغائب
    static let busId = "busId"                             // حافلته (عشان السائق يفلتر بلاغات حافلته)
    static let date = "date"                               // يوم الغياب yyyy-MM-dd
    static let reason = "reason"                           // السبب (اختياري، ما ينكتب لو فاضي)
    static let trip = "trip"                               // أي رحلة (ذهاب/عودة) — حقل إضافي من نموذج البلاغ
    static let createdAt = "createdAt"                     // وقت البلاغ بالملي ثانية (وقت الخادم)
}

// أسماء حقول الحافلة في /data/buses/{busId}
enum BusField {
    static let substitute = "substitute"                   // تكليف السائق البديل {driverId, from, to}
}

// أسماء حقول التكليف في /data/buses/{busId}/substitute — القيم الفاضية "" تعني ما فيه بديل
enum SubstituteField {
    static let driverId = "driverId"                       // السائق البديل
    static let from = "from"                               // من يوم yyyy-MM-dd
    static let to = "to"                                   // إلى يوم yyyy-MM-dd (شامل)
}

// أسماء حقول الرسالة في /messages
enum MessageField {
    static let from = "from"                               // اسم المرسل
    static let text = "text"                               // نص الرسالة
}
