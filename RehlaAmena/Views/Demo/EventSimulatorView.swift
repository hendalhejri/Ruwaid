#if DEBUG   // أداة عرض فقط — ما تنبني في نسخة المتجر (Release)
// =====================================================================
// EventSimulatorView — شاشة مؤقتة للعرض: أحداث + غياب + تكليف سائق بديل
// احذفيها (ومداخلها في الإعدادات) لما تجهز حساسات ESP32 وشاشة إدارة المدرسة
// =====================================================================

import SwiftUI

struct EventSimulatorView: View {
    @StateObject private var viewModel: EventSimulatorViewModel

    // مين فتح الشاشة (ولي أمر أو سائق) يحدد خيارات الطفل
    init(audience: SimulatorAudience) {
        _viewModel = StateObject(wrappedValue: EventSimulatorViewModel(audience: audience))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScenarioButton(title: "🌅 بدء يوم جديد", icon: "sunrise.fill",            // قبل العرض
                               isUrgent: false, isDisabled: viewModel.isSending, action: viewModel.requestNewDay)
                targetSection
                SectionTitle(text: "نقاط التفتيش (قارئ UHF)")
                ForEach(viewModel.checkpointButtons, id: \.title) { button in
                    ScenarioButton(title: button.title, icon: button.checkpoint == .busDoor ? "bus.fill" : "graduationcap.fill",
                                   isUrgent: false, isDisabled: !viewModel.canSend) { viewModel.pass(button.checkpoint, button.direction) }
                }
                ScenarioButton(title: "👥 طالبين مروا من باب الباص مع بعض", icon: "person.2.fill",
                               isUrgent: false, isDisabled: !viewModel.canSend, action: viewModel.passTogether)
                SectionTitle(text: "حساس المقاعد والطفل المنسي")
                ScenarioButton(title: viewModel.seatsOccupied ? "⚖️ المقاعد: ٢٥ كجم (اضغط لتفريغها)" : "⚖️ المقاعد: فاضية (اضغط لوضع وزن)",
                               icon: "scalemass.fill", isUrgent: false, isDisabled: !viewModel.canSend, action: viewModel.toggleSeatWeight)
                ScenarioButton(title: "🛑 إنهاء الرحلة", icon: "exclamationmark.triangle.fill",
                               isUrgent: true, isDisabled: !viewModel.canSend, action: viewModel.endTrip)
                SectionTitle(text: "المهل")
                ScenarioButton(title: "⏩ تجاوز المهلة الآن (تصعيد، نزل وما دخل…)", icon: "forward.fill",
                               isUrgent: true, isDisabled: viewModel.isSending, action: viewModel.skipTimeouts)
                if viewModel.canReportAbsence { absenceButton }
                SimulatorStatus(status: viewModel.statusMessage, error: viewModel.errorMessage)
                Divider().padding(.vertical, 8)
                SubstituteAssignmentSection()          // يمثّل إدارة المدرسة
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("محاكاة الأحداث")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.loadTargets() }
        .alert("بدء يوم جديد؟", isPresented: $viewModel.isConfirmingNewDay) {   // تأكيد قبل المسح
            Button("امسح وابدأ", role: .destructive, action: viewModel.startNewDay)
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("بيمسح كل المرور والتنبيهات ووزن المقاعد، ويرجّع كل الطلاب للبيت. بيانات الطلاب والسائقين والغياب ما تتأثر.")
        }
    }

    // اختيار الطفل: داخل صلاحيتك (يوصلك تنبيه) أو خارجها (اختبار: ما يوصل)
    private var targetSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("الحدث لمين؟")
                .font(.headline)
                .foregroundStyle(Color.textPrimary)
            if let note = viewModel.missingBusNote { InfoNoticeCard(message: note) }
            VStack(spacing: 0) {
                ForEach(viewModel.targets) { target in
                    SelectableRow(title: target.title, isSelected: viewModel.selectedTargetId == target.id) {
                        viewModel.selectedTargetId = target.id
                    }
                    if target.id != viewModel.targets.last?.id { Divider() }
                }
            }
            .cardStyle(padding: 16)
            if let hint = viewModel.selectedTarget?.hint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }

    // "ولي أمر سجّل غياب" — للسائق فقط
    private var absenceButton: some View {
        Button(action: viewModel.reportAbsence) {
            HStack(spacing: 12) {
                IconCircle(systemName: "person.crop.circle.badge.xmark", color: .warning, background: .warningLight)
                Text("ولي أمر سجّل غياب")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Image(systemName: "paperplane.fill")
                    .foregroundStyle(Color.brandPrimary)
            }
            .cardStyle(padding: 12)
        }
        .disabled(!viewModel.canSend)
    }
}

// قسم تكليف السائق البديل (إدارة المدرسة)
private struct SubstituteAssignmentSection: View {
    @StateObject private var viewModel = SubstituteAssignmentViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("تكليف سائق بديل")
                .font(.headline)
                .foregroundStyle(Color.textPrimary)
            Text("يمثّل شاشة إدارة المدرسة في النموذج الأولي")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
            busPicker
            Picker("المدة", selection: $viewModel.duration) {
                ForEach(SubstituteAssignmentViewModel.Duration.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(viewModel.currentAssignmentText)
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
            HStack(spacing: 12) {
                PrimaryButton(title: viewModel.assignButtonTitle, action: viewModel.assign)
                    .disabled(!viewModel.canAssign)
                    .opacity(viewModel.canAssign ? 1 : 0.5)
                Button("إلغاء التكليف", role: .destructive, action: viewModel.cancel)
                    .font(.headline)
                    .disabled(!viewModel.canCancel)
            }
            SimulatorStatus(status: viewModel.statusMessage, error: viewModel.errorMessage)
        }
        .onAppear { viewModel.load() }
    }

    // اختيار الحافلة
    private var busPicker: some View {
        VStack(spacing: 0) {
            ForEach(viewModel.buses, id: \.id) { bus in
                SelectableRow(title: viewModel.busLabel(for: bus), isSelected: viewModel.selectedBusId == bus.id) {
                    viewModel.selectedBusId = bus.id
                }
                if bus.id != viewModel.buses.last?.id { Divider() }
            }
        }
        .cardStyle(padding: 16)
    }
}

// زر سيناريو واحد
private struct ScenarioButton: View {
    let title: String
    let icon: String
    let isUrgent: Bool                                 // العاجل بالأحمر
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconCircle(systemName: icon,
                           color: isUrgent ? .danger : .brandPrimary,
                           background: isUrgent ? .dangerLight : .brandLight)
                Text(LocalizedStringKey(title))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .cardStyle(padding: 12)
        }
        .disabled(isDisabled)                          // ما نرسل عمليتين مع بعض
    }
}

// نتيجة آخر عملية
private struct SimulatorStatus: View {
    let status: String?
    let error: String?

    var body: some View {
        if let error {
            Text(error)
                .foregroundStyle(Color.danger)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        } else if let status {
            Label(status, systemImage: "checkmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(Color.safe)
        }
    }
}

#Preview {
    NavigationStack { EventSimulatorView(audience: .parent) }.previewEnvironment()
}
#endif
