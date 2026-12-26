import SwiftUI
import Foundation
import UIKit

struct SnifferView: View {
    @ObservedObject var viewModel: SnifferViewModel

    @State private var copiedLogs = false
    @State private var command = ""
    @State private var header = ""
    @State private var statusDid = ""
    @State private var batterySocDid = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    terminalCard
                    consoleCard
                    configCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle(L10n.t("Sniffer / UDS"))
            .onAppear {
                if !loaded { loadConfig() }
            }
        }
    }

    private var terminalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("Terminal CAN"))
                .font(.title3.bold())

            HStack(spacing: 12) {
                Button {
                    viewModel.toggleMonitor()
                } label: {
                    Text(viewModel.isMonitoring ? L10n.t("Zatrzymaj nasłuch") : L10n.t("Start ATMA (MS-CAN)"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isMonitoring ? Color.volvoError : Color.volvoAccent)

                Button {
                    viewModel.send(command)
                } label: {
                    Text(L10n.t("Wyślij"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(command.isEmpty)
            }

            Button {
                viewModel.scanCemDids()
            } label: {
                Text(viewModel.isScanningDids ? L10n.t("Skanowanie DID CEM...") : L10n.t("Skanuj DID CEM (HS-CAN)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isScanningDids)

            Button {
                let did = command.trimmingCharacters(in: .whitespacesAndNewlines)
                viewModel.readCemDid(did)
            } label: {
                Text(L10n.t("Czytaj DID CEM (HS-CAN)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Button {
                viewModel.scanCpmDids()
            } label: {
                Text(viewModel.isScanningDids ? L10n.t("Skanowanie DID CPM...") : L10n.t("Skanuj DID CPM (7E3, HS→MS)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isScanningDids)

            Button {
                let did = command.trimmingCharacters(in: .whitespacesAndNewlines)
                viewModel.readCpmDid(did)
            } label: {
                Text(L10n.t("Czytaj DID CPM (7E3, HS→MS)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Button {
                viewModel.scanEcmDids()
            } label: {
                Text(viewModel.isScanningDids ? L10n.t("Skanowanie DID ECM...") : L10n.t("Skanuj DID ECM (7E0, HS-CAN)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isScanningDids)

            Button {
                let did = command.trimmingCharacters(in: .whitespacesAndNewlines)
                viewModel.readEcmDid(did)
            } label: {
                Text(L10n.t("Czytaj DID ECM (7E0, HS-CAN)"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            TextField(L10n.t("Komenda AT / ramka / DID (np. 5F 32)"), text: $command)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))

        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var consoleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("Konsola"))
                    .font(.headline)
                Spacer()
                Button(copiedLogs ? L10n.t("Skopiowano") : L10n.t("Kopiuj")) {
                    copyConsoleLog()
                }
                .buttonStyle(.bordered)
                .font(.caption)
                .disabled(viewModel.console.isEmpty)
            }
            if viewModel.console.isEmpty {
                Text(L10n.t("Brak zdarzeń. Włącz nasłuch lub wyślij komendę."))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(viewModel.console.suffix(200)) { entry in
                            consoleRow(entry)
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func copyConsoleLog() {
        let text = viewModel.console.map(\.logLine).joined(separator: "\n")
        UIPasteboard.general.string = text
        copiedLogs = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copiedLogs = false
        }
    }

    private func consoleRow(_ entry: ConsoleEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(prefix(entry.direction))
                .foregroundStyle(color(entry.direction))
                .frame(width: 30, alignment: .leading)
            Text(entry.text)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Color.volvoOnSurface)
        }
    }

    private var configCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Konfiguracja UDS / DID"))
                .font(.title3.bold())
            field(L10n.t("Nagłówek CPM (ATSH)"), text: $header)
            field(L10n.t("DID statusu pieca"), text: $statusDid)
            field(L10n.t("DID SOC akumulatora (opcjonalnie)"), text: $batterySocDid)

            Button(L10n.t("Zapisz konfigurację")) {
                viewModel.save(
                    WebastoCommandConfig(
                        header: header,
                        statusDid: statusDid,
                        batterySocDid: batterySocDid
                    )
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.volvoAccent)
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
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func loadConfig() {
        let config = viewModel.config
        header = config.header
        statusDid = config.statusDid
        batterySocDid = config.batterySocDid ?? ""
        loaded = true
    }

    private func prefix(_ direction: ConsoleDirection) -> String {
        switch direction {
        case .tx: return "TX"
        case .rx: return "RX"
        case .system: return "·"
        }
    }

    private func color(_ direction: ConsoleDirection) -> Color {
        switch direction {
        case .tx: return .blue
        case .rx: return .volvoAccent
        case .system: return .volvoMuted
        }
    }

}
