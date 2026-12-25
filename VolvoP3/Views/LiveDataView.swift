import SwiftUI
import Charts
import Foundation

struct LiveDataView: View {
    @ObservedObject var viewModel: LiveDataViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    LiveChartsCard(viewModel: viewModel)
                    parametersCard
                    recorderCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle("Live Data")
            .onAppear { viewModel.ensurePolling() }
        }
    }

    private var parametersCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Parametry na żywo")
                .font(.title3.bold())
            paramRow("Napięcie akumulatora", batteryVoltageValue)
            paramRow("SOC akumulatora", percentValue(viewModel.telemetry.batterySocPct))
            paramRow("Prąd akumulatora", ampsValue(viewModel.telemetry.batteryCurrentA))
            paramRow("Temperatura płynu", celsiusValue(viewModel.telemetry.coolantTempC))
            paramRow("Temperatura oleju", celsiusValue(viewModel.telemetry.oilTempC))
            paramRow("Temperatura dolotowa", celsiusValue(viewModel.telemetry.intakeTempC))
            paramRow("Temperatura zewnętrzna", celsiusValue(viewModel.telemetry.outsideTempC))
            paramRow("Obroty silnika", rpmValue)
            paramRow("Obciążenie silnika", percentValue(viewModel.telemetry.engineLoadPct))
            paramRow("Ciśnienie w kolektorze", kpaValue(viewModel.telemetry.mapKpa))
            paramRow("Przepływ powietrza (MAF)", gpsValue(viewModel.telemetry.mafGs))
            paramRow("Przepustnica", percentValue(viewModel.telemetry.throttlePct))
            paramRow("Pedal gazu", percentValue(viewModel.telemetry.acceleratorPedalPct))
            paramRow("Moment obrotowy", percentValue(viewModel.telemetry.torquePct))
            paramRow("Ciśnienie atmosferyczne", kpaValue(viewModel.telemetry.baroKpa))
            paramRow("Ciśnienie paliwa", kpaValue(viewModel.telemetry.fuelPressureKpa))
            paramRow("Ciśnienie paliwa (rail)", kpaValue(viewModel.telemetry.fuelRailPressureKpa))
            paramRow("EGR", percentValue(viewModel.telemetry.egrPct))
            paramRow("Temperatura spalin 1", celsiusValue(viewModel.telemetry.egt1C))
            paramRow("Temperatura spalin 2", celsiusValue(viewModel.telemetry.egt2C))
            paramRow("Zużycie paliwa", lphValue(viewModel.telemetry.engineFuelRateLph))
            paramRow("Kąt wyprzedzenia", degreesValue(viewModel.telemetry.timingAdvanceDeg))
            paramRow("Napięcie sterownika", voltageValue(viewModel.telemetry.controlModuleVoltage))
            paramRow("Czas pracy silnika", runtimeValue)
            paramRow("Dystans z MIL", distanceValue)
            paramRow("Korekta paliwa (krótka)", percentValue(viewModel.telemetry.shortFuelTrimPct))
            paramRow("Korekta paliwa (długa)", percentValue(viewModel.telemetry.longFuelTrimPct))
            paramRow("Poziom paliwa", percentValue(viewModel.telemetry.fuelLevelPct))
            paramRow("Status pieca", webastoStatusLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var recorderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rejestrator jazdy")
                .font(.headline)
            HStack(spacing: 12) {
                if viewModel.isRecording {
                    Button {
                        viewModel.toggleTripPause()
                    } label: {
                        Image(systemName: viewModel.isTripPaused ? "play.circle.fill" : "pause.circle.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.volvoAccent)

                    Button {
                        viewModel.toggleRecording()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.volvoError)
                } else {
                    Button {
                        viewModel.toggleRecording()
                    } label: {
                        Image(systemName: "record.circle")
                            .font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.volvoError)

                    if viewModel.hasTripData {
                        ShareLink(item: viewModel.tripCsv()) {
                            Label("Eksport CSV", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        .tint(Color.volvoAccent)
                    }
                }
            }
            Text("Zapisuje napięcie, temperaturę płynu, obroty i prędkość co 1 s.")
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func paramRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(Color.volvoMuted)
            Spacer()
            Text(value)
                .bold()
        }
        .font(.subheadline)
    }

    private var batteryVoltageValue: String {
        viewModel.telemetry.voltage.map { String(format: "%.1f V", $0) } ?? "--"
    }

    private var rpmValue: String {
        viewModel.telemetry.rpm.map { "\($0) RPM" } ?? "--"
    }

    private func voltageValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f V", $0) } ?? "--"
    }

    private func celsiusValue(_ value: Double?) -> String {
        value.map { String(format: "%.0f °C", $0) } ?? "--"
    }

    private func percentValue(_ value: Double?) -> String {
        value.map { String(format: "%.0f %%", $0) } ?? "--"
    }

    private func ampsValue(_ value: Double?) -> String {
        value.map { String(format: "%+.1f A", $0) } ?? "--"
    }

    private func kpaValue(_ value: Double?) -> String {
        value.map { String(format: "%.0f kPa", $0) } ?? "--"
    }

    private func gpsValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f g/s", $0) } ?? "--"
    }

    private func lphValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f L/h", $0) } ?? "--"
    }

    private func degreesValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f°", $0) } ?? "--"
    }

    private var runtimeValue: String {
        viewModel.telemetry.runtimeSec.map(formatDuration) ?? "--"
    }

    private var distanceValue: String {
        viewModel.telemetry.distanceMilKm.map { "\($0) km" } ?? "--"
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    private var webastoStatusLabel: String {
        switch viewModel.telemetry.webastoStatus {
        case .unknown: return "nieznany"
        case .off: return "wyłączony"
        case .starting: return "rozruch"
        case .running: return "praca pełna"
        case .coolingDown: return "wychładzanie"
        case .error: return "błąd"
        }
    }

}

struct LiveChartsCard: View {
    @ObservedObject var viewModel: LiveDataViewModel
    @AppStorage("live_chart_selected_metrics") private var selectedMetricsRaw = "coolantTemp,rpm,speed"
    @State private var isMetricPickerPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Wykresy na żywo")
                    .font(.title3.bold())
                Spacer()
                Button {
                    isMetricPickerPresented = true
                } label: {
                    Label("Wybierz", systemImage: "line.3.horizontal.decrease.circle")
                }
                .buttonStyle(.bordered)
                .tint(Color.volvoAccent)
            }
            Text("\(connectionLabel) · \(busLabel)")
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)

            if orderedSelectedMetrics.isEmpty {
                Text("Zaznacz przynajmniej jeden parametr, aby zobaczyć wykresy.")
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(orderedSelectedMetrics) { metric in
                        metricChart(metric)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .sheet(isPresented: $isMetricPickerPresented) {
            MetricSelectionView(selectedMetrics: selectedMetricsBinding)
        }
    }

    private var selectedMetrics: Set<LiveMetric> {
        let metrics = selectedMetricsRaw
            .split(separator: ",")
            .map(String.init)
            .compactMap(LiveMetric.init(rawValue:))
        return Set(metrics)
    }

    private var selectedMetricsBinding: Binding<Set<LiveMetric>> {
        Binding(
            get: { selectedMetrics },
            set: { newMetrics in
                selectedMetricsRaw = LiveMetric.allCases
                    .filter { newMetrics.contains($0) }
                    .map(\.rawValue)
                    .joined(separator: ",")
            }
        )
    }

    private var orderedSelectedMetrics: [LiveMetric] {
        LiveMetric.allCases.filter { selectedMetrics.contains($0) }
    }

    private func metricChart(_ metric: LiveMetric) -> some View {
        let samples = viewModel.samples(for: metric)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(metric.title)
                    .font(.caption)
                    .foregroundStyle(Color.volvoMuted)
                Spacer()
                Text("\(formatValue(samples.last, unit: metric.unit)) \(metric.unit)")
                    .font(.caption.bold())
                    .foregroundStyle(Color.volvoOnSurface)
            }

            if samples.isEmpty {
                Text("Czekam na dane...")
                    .font(.caption2)
                    .foregroundStyle(Color.volvoMuted)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart {
                    ForEach(Array(samples.enumerated()), id: \.offset) { index, value in
                        AreaMark(
                            x: .value("Czas", index),
                            y: .value("Wartość", value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.volvoAccent.opacity(0.32),
                                    Color.volvoAccent.opacity(0.02)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Czas", index),
                            y: .value("Wartość", value)
                        )
                        .foregroundStyle(Color.volvoAccent)
                        .lineStyle(StrokeStyle(lineWidth: 1.5))
                    }
                }
                .chartYAxisLabel(metric.unit)
                .frame(height: 120)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
    }

    private var connectionLabel: String {
        switch viewModel.connectionState {
        case .disconnected: return "rozłączony"
        case .connecting: return "łączenie"
        case .connected: return "połączono"
        }
    }

    private var busLabel: String {
        switch viewModel.activeBus {
        case .none: return "brak szyny"
        case .msCan: return "MS-CAN"
        case .hsCan: return "HS-CAN"
        }
    }

    private func formatValue(_ value: Double?, unit: String) -> String {
        guard let value else { return "--" }
        switch unit {
        case "RPM", "km/h", "%", "kPa", "°C", "°":
            return String(format: "%.0f", value)
        case "V", "A", "g/s", "L/h":
            return String(format: "%.1f", value)
        default:
            return String(format: "%.1f", value)
        }
    }

    private struct MetricSelectionView: View {
        @Binding var selectedMetrics: Set<LiveMetric>
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            NavigationStack {
                List {
                    Section {
                        ForEach(LiveMetric.allCases) { metric in
                            Toggle(isOn: binding(for: metric)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(metric.title)
                                    Text(metric.unit)
                                        .font(.caption)
                                        .foregroundStyle(Color.volvoMuted)
                                }
                            }
                        }
                    } header: {
                        Text("Zaznacz parametry, które mają być widoczne jednocześnie")
                    }
                }
                .navigationTitle("Wybór wykresów")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Gotowe") { dismiss() }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }

        private func binding(for metric: LiveMetric) -> Binding<Bool> {
            Binding(
                get: { selectedMetrics.contains(metric) },
                set: { isSelected in
                    if isSelected {
                        selectedMetrics.insert(metric)
                    } else {
                        selectedMetrics.remove(metric)
                    }
                }
            )
        }
    }
}
