import Foundation                                      // TimeInterval

// يحدد اتجاه المرور من ترتيب قراءة هوائيي UHF — لكل طالب لحاله، فلو مر أكثر من طالب مع بعض كل واحد ينحسب صح
// خارجي ثم داخلي خلال النافذة = in ، داخلي ثم خارجي = out
struct PassDirectionDetector {
    let window: TimeInterval                           // أقصى وقت بين الهوائيين (٤ ثواني)

    init(window: TimeInterval = Config.Checkpoints.directionWindow) {
        self.window = window
    }

    // القراءات بأي ترتيب ولأي عدد طلاب → المرورات المكتملة مرتبة بالوقت
    func passes(from reads: [AntennaRead]) -> [DetectedPass] {
        let readsByStudent = Dictionary(grouping: reads, by: \.studentId)           // كل طالب لحاله
        return readsByStudent.values
            .flatMap(passesForOneStudent)
            .sorted { $0.time < $1.time }
    }

    // قراءات طالب واحد: أول هوائي ينتظر الثاني خلال النافذة
    private func passesForOneStudent(_ reads: [AntennaRead]) -> [DetectedPass] {
        var detected: [DetectedPass] = []
        var pending: AntennaRead?                      // أول هوائي في المرور الحالي
        for read in reads.sorted(by: { $0.time < $1.time }) {
            if let first = pending, first.antenna != read.antenna, read.time - first.time <= window {
                detected.append(DetectedPass(studentId: read.studentId,
                                             direction: first.antenna == .outer ? .in : .out,   // الترتيب يحدد الاتجاه
                                             time: read.time))
                pending = nil                          // المرور اكتمل
            } else {
                pending = read                         // بداية مرور جديد (أو نفس الهوائي تكرر أو انتهت النافذة)
            }
        }
        return detected
    }
}
