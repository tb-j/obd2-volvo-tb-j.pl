import SwiftUI
import Foundation

struct DashboardView: View {
    @ObservedObject var viewModel: DashboardViewModel
    @ObservedObject var liveViewModel: LiveDataViewModel
    @EnvironmentObject private var settings: SettingsRepository

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    connectionCard
                    drivingCard
                    injectionCard
                    airCard
                    powerCard
                    liveParametersCard
                    LiveChartsCard(viewModel: liveViewModel)
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
        }
    }

    private var connectionCard: some View {
        HStack(spacing: 12) {
            recordingControls
            Text(connectionStatusText)
                .font(.caption)
                .foregroundStyle(connectionStatusColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer()
            Toggle("Połączenie z adapterem", isOn: connectionBinding)
                .labelsHidden()
                .disabled(!viewModel.isBluetoothAvailable)
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var recordingControls: some View {
        HStack(spacing: 8) {
            if liveViewModel.isRecording {
                Button {
                    liveViewModel.toggleTripPause()
                } label: {
                    Image(systemName: liveViewModel.isTripPaused ? "play.circle.fill" : "pause.circle.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.volvoAccent)

                Button {
                    liveViewModel.toggleRecording()
                } label: {
                    Image(systemName: "stop.circle.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.volvoError)
            } else {
                Button {
                    liveViewModel.toggleRecording()
                } label: {
                    Image(systemName: "record.circle")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.volvoError)

                if liveViewModel.hasTripData {
                    ShareLink(item: liveViewModel.tripCsv()) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.title3)
                    }
                    .foregroundStyle(Color.volvoAccent)
                }
            }
        }
    }

    private var liveParametersCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Parametry na żywo")
                .font(.title3.bold())
            paramRow("Napięcie akumulatora", voltageValue(telemetry.voltage))
            paramRow("SOC akumulatora", percentValue(telemetry.batterySocPct))
            paramRow("Prąd akumulatora", ampsValue(telemetry.batteryCurrentA))
            paramRow("Temperatura płynu", celsiusValue(telemetry.coolantTempC))
            paramRow("Temperatura oleju", celsiusValue(telemetry.oilTempC))
            paramRow("Temperatura dolotowa", celsiusValue(telemetry.intakeTempC))
            paramRow("Temperatura zewnętrzna", celsiusValue(telemetry.outsideTempC))
            paramRow("Obroty silnika", rpmValue)
            paramRow("Obciążenie silnika", percentValue(telemetry.engineLoadPct))
            paramRow("Ciśnienie w kolektorze", kpaValue(telemetry.mapKpa))
            paramRow("Przepływ powietrza (MAF)", gpsValue(telemetry.mafGs))
            paramRow("Przepustnica", percentValue(telemetry.throttlePct))
            paramRow("Pedal gazu", percentValue(telemetry.acceleratorPedalPct))
            paramRow("Moment obrotowy", percentValue(telemetry.torquePct))
            paramRow("Ciśnienie atmosferyczne", kpaValue(telemetry.baroKpa))
            paramRow("Ciśnienie paliwa", kpaValue(telemetry.fuelPressureKpa))
            paramRow("Ciśnienie paliwa (rail)", kpaValue(telemetry.fuelRailPressureKpa))
            paramRow("EGR", percentValue(telemetry.egrPct))
            paramRow("Temperatura spalin 1", celsiusValue(telemetry.egt1C))
            paramRow("Temperatura spalin 2", celsiusValue(telemetry.egt2C))
            paramRow("Zużycie paliwa", lphValue(telemetry.engineFuelRateLph))
            paramRow("Kąt wyprzedzenia", degreesValue(telemetry.timingAdvanceDeg))
            paramRow("Napięcie sterownika", voltageValue(telemetry.controlModuleVoltage))
            paramRow("Czas pracy silnika", runtimeValue)
            paramRow("Dystans z MIL", distanceValue)
            paramRow("Korekta paliwa (krótka)", percentValue(telemetry.shortFuelTrimPct))
            paramRow("Korekta paliwa (długa)", percentValue(telemetry.longFuelTrimPct))
            paramRow("Poziom paliwa", percentValue(telemetry.fuelLevelPct))
            paramRow("Status pieca", webastoStatusLabel)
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

    private var connectionStatusText: String {
        switch viewModel.connectionState {
        case .disconnected: return "Rozłączony"
        case .connecting: return "Łączenie..."
        case .connected:
            return viewModel.connectedPeripheralName.map { "Połączono z \($0)" } ?? "Połączono"
        }
    }

    private var connectionStatusColor: Color {
        switch viewModel.connectionState {
        case .disconnected: return .volvoMuted
        case .connecting: return .blue
        case .connected: return .volvoSuccess
        }
    }

    private var connectionBinding: Binding<Bool> {
        Binding(
            get: {
                viewModel.connectionState != .disconnected || viewModel.isAutoConnecting
            },
            set: { enabled in
                if enabled {
                    viewModel.scanAndAutoConnect()
                } else {
                    viewModel.disconnect()
                }
            }
        )
    }

    private var telemetry: TelemetryData { viewModel.telemetry }

    private func sectionCard<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.bold())
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func tile(_ title: String, _ value: String, highlighted: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(highlighted ? Color.volvoError : Color.volvoOnSurface)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
    }

    private func pairRow(
        _ title: String,
        requested: String,
        actual: String,
        highlighted: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            HStack {
                Text("Zadane: \(requested)")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.volvoOnSurface)
                Spacer()
                Text("Rzeczywiste: \(actual)")
                    .font(.subheadline.bold())
                    .foregroundStyle(highlighted ? Color.volvoError : Color.volvoOnSurface)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
    }

    private var drivingCard: some View {
        sectionCard("Jazda i DPF") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                tile("EGT przed DPF", celsiusValue(telemetry.egt1C), highlighted: regenActive)
                tile("EGT za DPF", celsiusValue(telemetry.egt2C), highlighted: regenActive)
                tile("Sadza DPF", sootValue, highlighted: sootHigh)
                tile("Od regeneracji", regenDistanceValue)
                tile("Płyn chłodzący", celsiusValue(telemetry.coolantTempC))
                tile("Olej silnikowy", celsiusValue(telemetry.oilTempC))
            }
            if regenActive {
                Text("Trwa wypalanie DPF — nie gaś silnika.")
                    .font(.caption.bold())
                    .foregroundStyle(Color.volvoError)
            }
        }
    }

    private var injectionCard: some View {
        sectionCard("Układ wtryskowy i paliwowy") {
            pairRow(
                "Ciśnienie paliwa (rail)",
                requested: kpaValue(telemetry.frpRequestedKpa),
                actual: kpaValue(telemetry.fuelRailPressureKpa),
                highlighted: frpDiverged
            )
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    tile(
                        "Wtryskiwacz cyl. \(index + 1)",
                        injectorValue(index),
                        highlighted: injectorHighlighted(index)
                    )
                }
            }
            Text("Korekty bliskie 0 są prawidłowe; odchyłki powyżej ±1,5 mg/skok wymagają uwagi.")
                .font(.caption2)
                .foregroundStyle(Color.volvoMuted)
        }
    }

    private var airCard: some View {
        sectionCard("Doładowanie i powietrze") {
            pairRow(
                "Doładowanie (MAP)",
                requested: kpaValue(telemetry.mapRequestedKpa),
                actual: kpaValue(telemetry.mapKpa),
                highlighted: mapDiverged
            )
            pairRow(
                "EGR",
                requested: percentValue(telemetry.egrPct),
                actual: percentValue(telemetry.egrActualPct),
                highlighted: egrDiverged
            )
            tile("Przepływ powietrza (MAF)", gpsValue(telemetry.mafGs))
        }
    }

    private var powerCard: some View {
        sectionCard("Zasilanie i ładowanie") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                tile("Napięcie akumulatora", voltageValue(telemetry.voltage), highlighted: lowBattery)
                tile("SOC akumulatora", percentValue(telemetry.batterySocPct))
                tile("Prąd akumulatora", ampsValue(telemetry.batteryCurrentA))
                tile("Napięcie sterownika", voltageValue(telemetry.controlModuleVoltage))
            }
            if lowBattery {
                Text("Napięcie spoczynkowe niskie — sprawdź akumulator główny lub pomocniczy.")
                    .font(.caption.bold())
                    .foregroundStyle(Color.volvoError)
            }
        }
    }

    private var regenActive: Bool {
        (telemetry.egt1C ?? 0) > 550 || (telemetry.egt2C ?? 0) > 550
    }

    private var sootHigh: Bool {
        guard let soot = telemetry.sootValue else { return false }
        return settings.dpfConfig.sootUnit == "%" ? soot > 80 : soot > 20
    }

    private var sootValue: String {
        guard let soot = telemetry.sootValue else { return "--" }
        if settings.dpfConfig.sootUnit == "%" {
            return String(format: "%.0f %%", soot)
        }
        return String(format: "%.1f g", soot)
    }

    private var regenDistanceValue: String {
        telemetry.regenDistanceKm.map { "\($0) km" } ?? "--"
    }

    private func injectorValue(_ index: Int) -> String {
        guard telemetry.injectorCorrections.indices.contains(index) else { return "--" }
        return String(format: "%+.2f mg/skok", telemetry.injectorCorrections[index])
    }

    private func injectorHighlighted(_ index: Int) -> Bool {
        guard telemetry.injectorCorrections.indices.contains(index) else { return false }
        return abs(telemetry.injectorCorrections[index]) > 1.5
    }

    private var frpDiverged: Bool {
        guard let requested = telemetry.frpRequestedKpa,
              let actual = telemetry.fuelRailPressureKpa, requested > 0 else { return false }
        return abs(actual - requested) > requested * 0.1
    }

    private var mapDiverged: Bool {
        guard let requested = telemetry.mapRequestedKpa,
              let actual = telemetry.mapKpa, requested > 0 else { return false }
        return abs(actual - requested) > requested * 0.1
    }

    private var egrDiverged: Bool {
        guard let requested = telemetry.egrPct,
              let actual = telemetry.egrActualPct else { return false }
        return abs(actual - requested) > 10
    }

    private var lowBattery: Bool {
        (telemetry.voltage ?? 99) < 12.2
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

    private func celsiusValue(_ celsius: Double?) -> String {
        celsius.map { String(format: "%.0f°C", $0) } ?? "--"
    }

    private func percentValue(_ percent: Double?) -> String {
        percent.map { String(format: "%.0f%%", $0) } ?? "--"
    }

    private func kpaValue(_ value: Double?) -> String {
        value.map { String(format: "%.0f kPa", $0) } ?? "--"
    }

    private func gpsValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f g/s", $0) } ?? "--"
    }

    private func voltageValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f V", $0) } ?? "--"
    }

    private func ampsValue(_ value: Double?) -> String {
        value.map { String(format: "%+.1f A", $0) } ?? "--"
    }

    private func lphValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f L/h", $0) } ?? "--"
    }

    private func degreesValue(_ value: Double?) -> String {
        value.map { String(format: "%.1f°", $0) } ?? "--"
    }

    private var rpmValue: String {
        telemetry.rpm.map { "\($0) RPM" } ?? "--"
    }

    private var runtimeValue: String {
        telemetry.runtimeSec.map(formatDuration) ?? "--"
    }

    private var distanceValue: String {
        telemetry.distanceMilKm.map { "\($0) km" } ?? "--"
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
}
