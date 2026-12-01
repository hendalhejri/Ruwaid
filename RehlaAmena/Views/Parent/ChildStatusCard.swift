import SwiftUI

// بطاقة حالة الطفل مع خطوات الرحلة
struct ChildStatusCard: View {
    let child: Child
    let legTitle: String                               // "رحلة الذهاب" أو "رحلة العودة"
    let statusTitle: String
    let statusKind: EventKind
    let steps: [TripStepInfo]

    var body: some View {
        VStack(spacing: 18) {
            Label(legTitle, systemImage: "point.topleft.down.to.point.bottomright.curvepath")   // أي رحلة الحين
                .font(.caption.bold())
                .opacity(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
                InitialAvatar(initial: child.initial)
                VStack(alignment: .leading, spacing: 4) {
                    Text(child.name)
                        .font(.headline)
                    Text("\(child.shortGrade) · باص \(child.bus)")
                        .font(.footnote)
                        .opacity(0.7)
                }
                Spacer()
                Label(statusTitle, systemImage: "circle.fill")
                    .font(.footnote.bold())
                    .labelStyle(StatusLabelStyle())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(statusKind.color, in: Capsule())
            }
            Divider().overlay(.white.opacity(0.2))
            HStack(alignment: .top) {
                ForEach(steps) { TripStep(step: $0) }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(Color.brandPrimary, in: RoundedRectangle(cornerRadius: 20))
    }
}

// خطوة من خطوات الرحلة
struct TripStep: View {
    let step: TripStepInfo

    var body: some View {
        VStack(spacing: 6) {
            stepBadge
            Text(step.title)
                .font(.footnote.bold())
                .opacity(step.isDone ? 1 : 0.6)
            Text(step.time)
                .font(.caption2)
                .opacity(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    // صح لو خلصت، أو رقم الخطوة
    private var stepBadge: some View {
        Group {
            if step.isDone {
                Image(systemName: "checkmark")
            } else {
                Text(step.number.arabic)
            }
        }
        .font(.footnote.bold())
        .frame(width: 32, height: 32)
        .background(step.isDone ? Color.safe : Color.brandPrimary, in: Circle())
        .overlay { Circle().strokeBorder(.white.opacity(step.isDone ? 0 : 0.3), lineWidth: 2) }
    }
}
