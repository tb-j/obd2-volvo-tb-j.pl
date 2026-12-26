import SwiftUI
import CoreBluetooth
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsRepository
    @ObservedObject private var repository: VolvoP3Repository
    @ObservedObject private var transport: BluetoothTransport

    @State private var copiedLogs = false

    init(repository: VolvoP3Repository, transport: BluetoothTransport) {
        self.repository = repository
        self.transport = transport
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    appearanceCard
                    devicesCard
                    connectionLogCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle(L10n.t("Ustawienia"))
        }
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Wygląd"))
                .font(.headline)
            Picker(L10n.t("Motyw"), selection: themeBinding) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.title).tag(theme)
                }
            }
            .pickerStyle(.segmented)

            Picker(L10n.t("Język"), selection: languageBinding) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.segmented)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(
            get: { settings.appTheme },
            set: { settings.appTheme = $0 }
        )
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { settings.language },
            set: { settings.language = $0 }
        )
    }

    private var devicesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle()
                    .fill(stateColor)
                    .frame(width: 10, height: 10)
                Text(stateLabel)
                    .font(.headline)
            }

            Text(L10n.t("Wykryte urządzenia"))
                .font(.headline)

            if !transport.isBluetoothAvailable {
                Text(L10n.t("Włącz Bluetooth, aby skanować."))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoError)
            }

            HStack {
                Button(L10n.t("Skanuj")) { transport.startScan() }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.volvoAccent)
                Button(L10n.t("Wyczyść")) { transport.clearScanHistory() }
                    .buttonStyle(.bordered)
                    .disabled(transport.discoveredPeripherals.isEmpty)
            }

            if transport.discoveredPeripherals.isEmpty {
                Text(L10n.t("Nie znaleziono urządzeń — naciśnij „Skanuj”."))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
            } else {
                ForEach(transport.discoveredPeripherals, id: \.identifier) { peripheral in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(peripheral.name ?? L10n.t("Urządzenie bez nazwy"))
                                .font(.subheadline)
                            Text(peripheral.identifier.uuidString)
                                .font(.caption)
                                .foregroundStyle(Color.volvoMuted)
                        }
                        Spacer()
                        Button(L10n.t("Połącz")) {
                            connect(peripheral)
                        }
                        .buttonStyle(.bordered)
                        .disabled(repository.connectionState == .connecting)
                    }
                    .padding(12)
                    .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var connectionLogCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("Dziennik połączenia"))
                    .font(.headline)
                Spacer()
                Button(copiedLogs ? L10n.t("Skopiowano") : L10n.t("Kopiuj logi")) {
                    copyConsoleLog()
                }
                .buttonStyle(.bordered)
                .font(.caption)
                .disabled(repository.console.isEmpty)
            }

            if recentSystemEntries.isEmpty {
                Text(L10n.t("Brak zdarzeń — uruchom skanowanie lub połącz się z adapterem."))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
            } else {
                ForEach(recentSystemEntries) { entry in
                    Text(entry.text)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Color.volvoOnSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var recentSystemEntries: [ConsoleEntry] {
        Array(repository.console.filter { $0.direction == .system }.suffix(8))
    }

    private var stateLabel: String {
        switch repository.connectionState {
        case .disconnected: return L10n.t("Rozłączony")
        case .connecting: return L10n.t("Łączenie...")
        case .connected:
            let name = transport.connectedPeripheralName ?? L10n.t("urządzeniem BLE")
            return L10n.f("Połączono z %@", name)
        }
    }

    private var stateColor: Color {
        switch repository.connectionState {
        case .disconnected: return .volvoError
        case .connecting: return .blue
        case .connected: return .volvoSuccess
        }
    }

    private func connect(_ peripheral: CBPeripheral) {
        Task { await repository.connectAndInitialize(peripheral) }
    }

    private func copyConsoleLog() {
        let text = repository.console.map(\.logLine).joined(separator: "\n")
        UIPasteboard.general.string = text
        copiedLogs = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copiedLogs = false
        }
    }
}
