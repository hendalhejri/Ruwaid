// =====================================================================
// TripReplayView — "إعادة رحلة حقيقية": الشاشة فقط
// المنطق في TripReplayViewModel، وقراءة الملف في TripFileLoader
// المسارات: Geolife (Microsoft Research) في Resources/demo_bus_trip.csv، وتسجيل الرياض في Resources/riyadh_trip.csv
// =====================================================================

import SwiftUI

struct TripReplayView: View {
    @StateObject private var viewModel = TripReplayViewModel()

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill")   // أيقونة مسار
                .font(.system(size: 50))
                .foregroundStyle(viewModel.isRunning ? .green : .gray)
            Text("إعادة رحلة باص حقيقية")
                .font(.title2.bold())
            Text(viewModel.creditText)                       // مصدر المسار المختار
                .font(.caption)
                .foregroundStyle(.secondary)
            routePicker                                      // اختيار المسار (GeoLife افتراضيًا)
            ProgressView(value: viewModel.progress)
            Text(viewModel.positionText)
                .font(.system(.body, design: .monospaced))
            speedPicker
            Text(viewModel.sentCountText)
            if let error = viewModel.errorMessage {          // الخطأ بالأحمر (نفس المكان القديم)
                Text(error).foregroundStyle(.red).multilineTextAlignment(.center)
            }
            Button(viewModel.toggleButtonTitle, action: viewModel.toggleReplay)
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isRunning ? .red : .green)
                .disabled(!viewModel.canStart)               // ما يشتغل لو الملف ما انقرى
        }
        .padding()
        .onAppear { viewModel.loadTrip() }                   // نقرأ الملف أول ما تنفتح
        .onDisappear { viewModel.stop() }                    // نوقف لو طلعنا
    }

    // اختيار المسار: رحلة GeoLife (بكين) أو مسار الرياض — ما يتغيّر والرحلة شغالة
    private var routePicker: some View {
        Picker("المسار", selection: $viewModel.selectedRoute) {
            ForEach(viewModel.routeOptions) { route in
                Text(route.title).tag(route)
            }
        }
        .pickerStyle(.menu)                                  // النصوص طويلة على segmented
        .disabled(viewModel.isRunning)
    }

    // اختيار سرعة الإعادة (×1، ×5، ×20)
    private var speedPicker: some View {
        Picker("التسريع", selection: $viewModel.speedMultiplier) {
            ForEach(viewModel.speedOptions, id: \.self) { option in
                Text("×\(Int(option))").tag(option)
            }
        }
        .pickerStyle(.segmented)
        .disabled(viewModel.isRunning)                       // ما نغيّرها والرحلة شغالة
    }
}

#Preview {
    TripReplayView()
}
