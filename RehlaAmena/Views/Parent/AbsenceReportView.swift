import SwiftUI

// الإبلاغ عن غياب
struct AbsenceReportView: View {
    @Environment(\.dismiss) private var dismiss                    // يقفل الشاشة بعد التأكيد
    @EnvironmentObject private var session: LiveTripViewModel      // عشان الحالة تتغير في كل الشاشات
    @StateObject private var viewModel = AbsenceReportViewModel()  // حالة النموذج

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                childSummary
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
                PrimaryButton(title: "إرسال البلاغ") { viewModel.submit(using: session) }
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

    // اسم الطفل وباصه
    private var childSummary: some View {
        HStack(spacing: 12) {
            InitialAvatar(initial: viewModel.child.initial, size: 40, color: .white, background: .brandPrimary)
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.child.name).font(.subheadline.bold())
                Text("الصف الثالث · باص ١٢").font(.caption).foregroundStyle(Color.textSecondary)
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
