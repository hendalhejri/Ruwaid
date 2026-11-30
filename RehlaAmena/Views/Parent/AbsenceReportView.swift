import SwiftUI

// الإبلاغ عن غياب
struct AbsenceReportView: View {
    @Environment(\.dismiss) private var dismiss                    // يقفل الشاشة بعد التأكيد
    @EnvironmentObject private var family: FamilyViewModel         // الأطفال، والبلاغ يحدّث حالتهم في كل الشاشات
    @StateObject private var viewModel: AbsenceReportViewModel     // حالة النموذج

    // preselectedChildId: لو انفتح من ملف طفل معيّن
    init(preselectedChildId: String? = nil) {
        _viewModel = StateObject(wrappedValue: AbsenceReportViewModel(preselectedChildId: preselectedChildId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if family.childCards.count > 1 {
                    Text("أي طفل؟").font(.headline)                 // اختيار الطفل لو عنده أكثر من طفل
                    childOptionsList
                } else if let child = family.childCards.first {
                    childSummary(child)
                }
                Text("متى؟").font(.headline).padding(.top, 8)
                Picker("اليوم", selection: $viewModel.selectedDay) {
                    Text("اليوم").tag(AbsenceReportViewModel.Day.today)
                    Text("غداً").tag(AbsenceReportViewModel.Day.tomorrow)
                }
                .pickerStyle(.segmented)
                Text("أي رحلة؟").font(.headline).padding(.top, 8)
                tripOptionsList
                Text("السبب (اختياري)").font(.headline).padding(.top, 8)
                TextField("مثلاً: موعد طبي", text: $viewModel.reason, axis: .vertical)
                    .lineLimit(3...5)
                    .inputTextStyle()                           // نص الحقل بألوان التطبيق
                    .cardStyle()
                noticeLabel
                PrimaryButton(title: "إرسال البلاغ") { viewModel.submit(using: family) }
                    .padding(.top, 8)
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("الإبلاغ عن غياب")
        .navigationBarTitleDisplayMode(.inline)
        .alert("تم إرسال البلاغ", isPresented: $viewModel.isShowingConfirmation) {
            Button("تم") { dismiss() }
        } message: {
            Text(viewModel.confirmationMessage)
        }
    }

    // اختيار الطفل — نفس شكل خيارات "أي رحلة؟"
    private var childOptionsList: some View {
        VStack(spacing: 0) {
            ForEach(family.childCards) { child in
                SelectableRow(title: "\(child.name) · \(child.shortGrade)",
                              isSelected: viewModel.isSelectedChild(child, among: family.childCards)) { viewModel.selectChild(child) }
                if child.id != family.childCards.last?.id { Divider() }
            }
        }
        .cardStyle(padding: 16)
    }

    // اسم الطفل وباصه (لو عنده طفل واحد)
    private func childSummary(_ child: Child) -> some View {
        HStack(spacing: 12) {
            InitialAvatar(initial: child.initial, size: 40, color: .white, background: .brandPrimary)
            VStack(alignment: .leading, spacing: 2) {
                Text(child.name).font(.subheadline.bold())
                Text("\(child.shortGrade) · باص \(child.bus)").font(.caption).foregroundStyle(Color.textSecondary)
            }
        }
        .cardStyle(padding: 12)
    }

    // خيارات الرحلة
    private var tripOptionsList: some View {
        VStack(spacing: 0) {
            ForEach(viewModel.tripOptions, id: \.self) { option in
                SelectableRow(title: option, isSelected: viewModel.isSelected(option)) { viewModel.select(option) }
                if !viewModel.isLastOption(option) { Divider() }
            }
        }
        .cardStyle(padding: 16)
    }

    private var noticeLabel: some View {
        Label("سنبلغ المدرسة وقائد المركبة، ولن تصلك تنبيهات عدم الركوب في هذا اليوم", systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(Color.brandPrimary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.brandLight, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    NavigationStack { AbsenceReportView() }.previewEnvironment()
}
