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
            Toggle(L10n.t("Połączenie z adapterem"), isOn: connectionBinding)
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
            Text(L10n.t("Parametry na żywo"))
                .font(.title3.bold())
            paramRow(L10n.t("Napięcie akumulatora"), voltageValue(telemetry.voltage))
            paramRow(L10n.t("SOC akumulatora"), percentValue(telemetry.batterySocPct))
            paramRow(L10n.t("Prąd akumulatora"), ampsValue(telemetry.batteryCurrentA))
            paramRow(L10n.t("Temperatura płynu"), celsiusValue(telemetry.coolantTempC))
            paramRow(L10n.t("Temperatura oleju"), celsiusValue(telemetry.oilTempC))
            paramRow(L10n.t("Temperatura dolotowa"), celsiusValue(telemetry.intakeTempC))
            paramRow(L10n.t("Temperatura zewnętrzna"), celsiusValue(telemetry.outsideTempC))
            paramRow(L10n.t("Obroty silnika"), rpmValue)
            paramRow(L10n.t("Obciążenie silnika"), percentValue(telemetry.engineLoadPct))
            paramRow(L10n.t("Ciśnienie w kolektorze"), kpaValue(telemetry.mapKpa))
            paramRow(L10n.t("Przepływ powietrza (MAF)"), gpsValue(telemetry.mafGs))
            paramRow(L10n.t("Przepustnica"), percentValue(telemetry.throttlePct))
            paramRow(L10n.t("Pedal gazu"), percentValue(telemetry.acceleratorPedalPct))
            paramRow(L10n.t("Moment obrotowy"), percentValue(telemetry.torquePct))
            paramRow(L10n.t("Ciśnienie atmosferyczne"), kpaValue(telemetry.baroKpa))
            paramRow(L10n.t("Ciśnienie paliwa"), kpaValue(telemetry.fuelPressureKpa))
            paramRow(L10n.t("Ciśnienie paliwa (rail)"), kpaValue(telemetry.fuelRailPressureKpa))
            paramRow(L10n.t("EGR"), percentValue(telemetry.egrPct))
            paramRow(L10n.t("Temperatura spalin 1"), celsiusValue(telemetry.egt1C))
            paramRow(L10n.t("Temperatura spalin 2"), celsiusValue(telemetry.egt2C))
            paramRow(L10n.t("Zużycie paliwa"), lphValue(telemetry.engineFuelRateLph))
            paramRow(L10n.t("Kąt wyprzedzenia"), degreesValue(telemetry.timingAdvanceDeg))
            paramRow(L10n.t("Napięcie sterownika"), voltageValue(telemetry.controlModuleVoltage))
            paramRow(L10n.t("Czas pracy silnika"), runtimeValue)
            paramRow(L10n.t("Dystans z MIL"), distanceValue)
            paramRow(L10n.t("Korekta paliwa (krótka)"), percentValue(telemetry.shortFuelTrimPct))
            paramRow(L10n.t("Korekta paliwa (długa)"), percentValue(telemetry.longFuelTrimPct))
            paramRow(L10n.t("Poziom paliwa"), percentValue(telemetry.fuelLevelPct))
            paramRow(L10n.t("Status pieca"), webastoStatusLabel)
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
        case .disconnected: return L10n.t("Rozłączony")
        case .connecting: return L10n.t("Łączenie...")
        case .connected:
            return viewModel.connectedPeripheralName.map { L10n.f("Połączono z %@", $0) } ?? L10n.t("Połączono")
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
                Text("\(L10n.t("Zadane:")) \(requested)")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.volvoOnSurface)
                Spacer()
                Text("\(L10n.t("Rzeczywiste:")) \(actual)")
                    .font(.subheadline.bold())
                    .foregroundStyle(highlighted ? Color.volvoError : Color.volvoOnSurface)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
    }

    private var drivingCard: some View {
        sectionCard(L10n.t("Jazda i DPF")) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                tile(L10n.t("EGT przed DPF"), celsiusValue(telemetry.egt1C), highlighted: regenActive)
                tile(L10n.t("EGT za DPF"), celsiusValue(telemetry.egt2C), highlighted: regenActive)
                tile(L10n.t("Sadza DPF"), sootValue, highlighted: sootHigh)
                tile(L10n.t("Od regeneracji"), regenDistanceValue)
                tile(L10n.t("Płyn chłodzący"), celsiusValue(telemetry.coolantTempC))
                tile(L10n.t("Olej silnikowy"), celsiusValue(telemetry.oilTempC))
            }
            if regenActive {
                Text(L10n.t("Trwa wypalanie DPF — nie gaś silnika."))
                    .font(.caption.bold())
                    .foregroundStyle(Color.volvoError)
            }
        }
    }

    private var injectionCard: some View {
        sectionCard(L10n.t("Układ wtryskowy i paliwowy")) {
            pairRow(
                L10n.t("Ciśnienie paliwa (rail)"),
                requested: kpaValue(telemetry.frpRequestedKpa),
                actual: kpaValue(telemetry.fuelRailPressureKpa),
                highlighted: frpDiverged
            )
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    tile(
                        L10n.f("Wtryskiwacz cyl. %d", index + 1),
                        injectorValue(index),
                        highlighted: injectorHighlighted(index)
                    )
                }
            }
            Text(L10n.t("Korekty bliskie 0 są prawidłowe; odchyłki powyżej ±1,5 mg/skok wymagają uwagi."))
                .font(.caption2)
                .foregroundStyle(Color.volvoMuted)
        }
    }

    private var airCard: some View {
        sectionCard(L10n.t("Doładowanie i powietrze")) {
            pairRow(
                L10n.t("Doładowanie (MAP)"),
                requested: kpaValue(telemetry.mapRequestedKpa),
                actual: kpaValue(telemetry.mapKpa),
                highlighted: mapDiverged
            )
            pairRow(
                L10n.t("EGR"),
                requested: percentValue(telemetry.egrPct),
                actual: percentValue(telemetry.egrActualPct),
                highlighted: egrDiverged
            )
            tile(L10n.t("Przepływ powietrza (MAF)"), gpsValue(telemetry.mafGs))
        }
    }

    private var powerCard: some View {
        sectionCard(L10n.t("Zasilanie i ładowanie")) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                tile(L10n.t("Napięcie akumulatora"), voltageValue(telemetry.voltage), highlighted: lowBattery)
                tile(L10n.t("SOC akumulatora"), percentValue(telemetry.batterySocPct))
                tile(L10n.t("Prąd akumulatora"), ampsValue(telemetry.batteryCurrentA))
                tile(L10n.t("Napięcie sterownika"), voltageValue(telemetry.controlModuleVoltage))
            }
            if lowBattery {
                Text(L10n.t("Napięcie spoczynkowe niskie — sprawdź akumulator główny lub pomocniczy."))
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
        case .unknown: return L10n.t("nieznany")
        case .off: return L10n.t("wyłączony")
        case .starting: return L10n.t("rozruch")
        case .running: return L10n.t("praca pełna")
        case .coolingDown: return L10n.t("wychładzanie")
        case .error: return L10n.t("błąd")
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
