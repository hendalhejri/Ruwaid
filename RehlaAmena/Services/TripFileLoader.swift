import Foundation                                      // Bundle و ISO8601DateFormatter

// يقرأ نقاط رحلة مسجّلة
protocol TripFileLoading {
    func loadTripPoints() throws -> [TripPoint]        // يرمي TripFileError لو فيه مشكلة
}

// يقرأ ملف CSV من داخل التطبيق (أول سطر عناوين: time,lat,lng)
struct TripFileLoader: TripFileLoading {
    private let fileName: String                       // اسم الملف بدون امتداد
    private let fileExtension: String                  // الامتداد
    private let bundle: Bundle                         // وين نلقى الملف
    private let dateFormatter = ISO8601DateFormatter() // يفهم أوقات مثل 2008-10-20T11:41:05Z

    init(fileName: String = Config.TripReplay.fileName,
         fileExtension: String = Config.TripReplay.fileExtension,
         bundle: Bundle = .main) {
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.bundle = bundle
    }

    func loadTripPoints() throws -> [TripPoint] {
        let text = try readFileText()                  // نقرأ الملف كنص
        let points = parsePoints(from: text)           // نحوّله لنقاط
        guard !points.isEmpty else { throw TripFileError.emptyOrInvalid }   // ولا نقطة صحيحة
        return points
    }

    // يلقى الملف في الـ Bundle ويقرأه
    private func readFileText() throws -> String {
        guard let url = bundle.url(forResource: fileName, withExtension: fileExtension) else {
            throw TripFileError.fileNotFound(fileName: fileName)      // الملف مو مضاف للـ Target
        }
        do {
            return try String(contentsOf: url, encoding: .utf8)       // نقرأه بترميز UTF-8
        } catch {
            throw TripFileError.unreadable(fileName: fileName)
        }
    }

    // النص → نقاط (يتخطى سطر العناوين وأي سطر تالف)
    private func parsePoints(from text: String) -> [TripPoint] {
        text.split(whereSeparator: \.isNewline)        // نقسم لأسطر
            .dropFirst()                               // نتخطى العناوين
            .compactMap(parseLine)                     // compactMap يتجاهل الأسطر اللي ترجع nil
    }

    // سطر وحد → نقطة أو nil لو السطر تالف
    private func parseLine(_ line: Substring) -> TripPoint? {
        let columns = line.split(separator: ",")       // نقسم بالفواصل
        guard columns.count == Config.TripReplay.csvColumnCount,
              let time = dateFormatter.date(from: String(columns[0])),   // العمود ١: الوقت
              let latitude = Double(columns[1]),                         // العمود ٢: خط العرض
              let longitude = Double(columns[2]) else { return nil }     // العمود ٣: خط الطول
        return TripPoint(time: time, lat: latitude, lng: longitude)
    }
}
