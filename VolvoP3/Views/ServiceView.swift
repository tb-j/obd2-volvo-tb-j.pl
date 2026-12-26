import SwiftUI
import Foundation

struct ServiceView: View {
    @ObservedObject var viewModel: ServiceViewModel

    @State private var lowVoltageEnabled = true
    @State private var lowVoltageThreshold = "11.8"
    @State private var highCoolantEnabled = true
    @State private var highCoolantThreshold = "105"
    @State private var newDtcEnabled = true

    @State private var sootDid = ""
    @State private var sootScale = "1.0"
    @State private var regenDid = ""
    @State private var sriCommand = ""
    @State private var vehicleModel = ""
    @State private var vehicleYear = ""
    @State private var vehicleEngine = ""
    @State private var readOnlyMode = true
    @State private var confirmWrites = true
    @State private var validateHex = true
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    vehicleCard
                    safetyCard
                    dpfCard
                    alertsCard
                    sriCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle(L10n.t("Serwis"))
            .onAppear {
                if !loaded { load() }
            }
        }
    }

    private var vehicleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Profil pojazdu"))
                .font(.headline)
            field(L10n.t("Model"), text: $vehicleModel)
            field(L10n.t("Rocznik"), text: $vehicleYear)
            field(L10n.t("Silnik"), text: $vehicleEngine)
            Button(L10n.t("Zapisz profil")) {
                viewModel.saveVehicle(
                    VehicleProfile(
                        model: vehicleModel,
                        year: Int(vehicleYear) ?? 2016,
                        engine: vehicleEngine,
                        note: "polift"
                    )
                )
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var safetyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("Bezpieczeństwo"))
                .font(.headline)
            Toggle(L10n.t("Tryb tylko do odczytu (blokuje zapisy i kasowanie)"), isOn: $readOnlyMode)
            Toggle(L10n.t("Potwierdzaj zapisy"), isOn: $confirmWrites)
            Toggle(L10n.t("Waliduj bajty HEX przed zapisem"), isOn: $validateHex)
            Button(L10n.t("Zapisz ustawienia bezpieczeństwa")) {
                viewModel.saveSafety(
                    SafetySettings(
                        readOnlyMode: readOnlyMode,
                        confirmWrites: confirmWrites,
                        validateHex: validateHex
                    )
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(readOnlyMode ? Color.volvoSuccess : Color.volvoError)
            Text(readOnlyMode
                 ? L10n.t("Zapisy do auta są zablokowane. To najbezpieczniejszy stan.")
                 : L10n.t("Zapisy odblokowane. Każdy zapis wykonuj świadomie."))
                .font(.caption)
                .foregroundStyle(readOnlyMode ? Color.volvoSuccess : Color.volvoError)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var dpfCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("DPF (diesel)"))
                .font(.headline)
            field(L10n.t("DID sadzy (np. z podsłuchu)"), text: $sootDid)
            field(L10n.t("Mnożnik skali sadzy"), text: $sootScale)
            field(L10n.t("DID regeneracji"), text: $regenDid)
            Button(L10n.t("Zapisz DID DPF")) {
                viewModel.saveDpf(
                    DpfConfig(
                        sootDid: sootDid,
                        sootScale: Double(sootScale) ?? 1.0,
                        regenDid: regenDid
                    )
                )
            }
            .buttonStyle(.bordered)
            Button(L10n.t("Odczytaj DPF")) { viewModel.readDpf() }
                .buttonStyle(.borderedProminent)
                .tint(Color.volvoAccent)

            if let value = viewModel.dpf.sootValue {
                Text(L10n.f("Sadza: %.1f %@", value, viewModel.dpfConfig.sootUnit))
                    .font(.subheadline.bold())
            }
            if let raw = viewModel.dpf.sootRaw {
                Text(L10n.f("Surowe: %@", raw))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color.volvoMuted)
            }
            if let regen = viewModel.dpf.regenStatus {
                Text(L10n.f("Regeneracja: %@", regen))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color.volvoMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var alertsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("Alerty"))
                .font(.headline)
            Toggle(L10n.t("Niskie napięcie"), isOn: $lowVoltageEnabled)
            field(L10n.t("Próg napięcia (V)"), text: $lowVoltageThreshold)
            Toggle(L10n.t("Wysoka temperatura płynu"), isOn: $highCoolantEnabled)
            field(L10n.t("Próg temperatury (°C)"), text: $highCoolantThreshold)
            Toggle(L10n.t("Nowy błąd DTC"), isOn: $newDtcEnabled)
            Button(L10n.t("Zapisz alerty")) {
                viewModel.saveAlerts(
                    AlertSettings(
                        lowVoltageEnabled: lowVoltageEnabled,
                        lowVoltageThreshold: Double(lowVoltageThreshold) ?? 11.8,
                        highCoolantEnabled: highCoolantEnabled,
                        highCoolantThreshold: Double(highCoolantThreshold) ?? 105,
                        newDtcEnabled: newDtcEnabled
                    )
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.volvoAccent)

            if !viewModel.alertEvents.isEmpty {
                Text(L10n.t("Historia alertów"))
                    .font(.subheadline.bold())
                ForEach(viewModel.alertEvents.prefix(10)) { event in
                    Text("• \(event.message)")
                        .font(.caption)
                        .foregroundStyle(Color.volvoMuted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var sriCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("Komenda SRI"))
                .font(.headline)
            field(L10n.t("Payload UDS dla CEM (np. 31 01 ...)"), text: $sriCommand)
            Button(L10n.t("Zapisz komendę SRI")) {
                viewModel.saveSri(sriCommand)
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func field(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            TextField(label, text: text)
                .autocorrectionDisabled()
                .padding(10)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func load() {
        let alerts = viewModel.alertSettings
        lowVoltageEnabled = alerts.lowVoltageEnabled
        lowVoltageThreshold = String(alerts.lowVoltageThreshold)
        highCoolantEnabled = alerts.highCoolantEnabled
        highCoolantThreshold = String(alerts.highCoolantThreshold)
        newDtcEnabled = alerts.newDtcEnabled
        let dpf = viewModel.dpfConfig
        sootDid = dpf.sootDid
        sootScale = String(dpf.sootScale)
        regenDid = dpf.regenDid
        sriCommand = viewModel.sriCommand
        vehicleModel = viewModel.vehicleProfile.model
        vehicleYear = String(viewModel.vehicleProfile.year)
        vehicleEngine = viewModel.vehicleProfile.engine
        let safety = viewModel.safetySettings
        readOnlyMode = safety.readOnlyMode
        confirmWrites = safety.confirmWrites
        validateHex = safety.validateHex
        loaded = true
    }
}
