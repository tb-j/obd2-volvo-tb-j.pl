import SwiftUI

private enum ClearTarget: String, Identifiable {
    case obd
    case ecm
    case cem

    var id: String { rawValue }
}

struct DiagnosticsView: View {
    @ObservedObject var viewModel: DiagnosticsViewModel
    @State private var clearTarget: ClearTarget?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    actionsCard
                    measurementsCard
                    if !viewModel.message.isEmpty {
                        Text(viewModel.message)
                            .font(.subheadline)
                            .foregroundStyle(Color.volvoMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    dtcListCard
                    freezeFrameCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle(L10n.t("Diagnostyka"))
            .alert(item: $clearTarget) { target in
                Alert(
                    title: Text(L10n.t("Potwierdź kasowanie")),
                    message: Text(L10n.t("Kasowanie resetuje gotowość OBD i nie naprawia przyczyny usterki.")),
                    primaryButton: .destructive(Text(L10n.t("Kasuj"))) { performClear(target) },
                    secondaryButton: .cancel()
                )
            }
        }
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                viewModel.runFullDiagnostics()
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isFullScanning {
                        ProgressView()
                    }
                    Text(viewModel.isFullScanning ? L10n.t("Skanuję moduły…") : L10n.t("Pełna diagnostyka błędów"))
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.volvoAccent)
            .disabled(viewModel.isFullScanning)

            Text(L10n.t("Błędy silnika (OBD2)"))
                .font(.headline)
            if viewModel.readOnly {
                Text(L10n.t("Kasowanie zablokowane — tryb tylko do odczytu."))
                    .font(.caption)
                    .foregroundStyle(Color.volvoSuccess)
            }
            HStack(spacing: 8) {
                actionButton(L10n.t("Bieżące"), disabled: viewModel.isFullScanning) { viewModel.readCurrent() }
                actionButton(L10n.t("Pending"), disabled: viewModel.isFullScanning) { viewModel.readPending() }
                actionButton(L10n.t("Kasuj"), destructive: true, disabled: viewModel.isFullScanning) { clearTarget = .obd }
            }

            Text(L10n.t("Moduły (UDS 0x19)"))
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                ForEach(viewModel.modules) { module in
                    Button(module.name) {
                        viewModel.readModule(module)
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                    .frame(maxWidth: .infinity)
                    .disabled(viewModel.isFullScanning)
                }
            }
            HStack(spacing: 8) {
                actionButton(L10n.t("Kasuj ECM"), destructive: true, disabled: viewModel.isFullScanning) { clearTarget = .ecm }
                actionButton(L10n.t("Kasuj CEM"), destructive: true, disabled: viewModel.isFullScanning) { clearTarget = .cem }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var measurementsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("Pomiary"))
                .font(.headline)
            NavigationLink {
                LiveDashboardConfigView()
            } label: {
                HStack {
                    Text(L10n.t("DID-y wskaźników DPF, wtrysku i doładowania"))
                        .font(.subheadline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.volvoMuted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func actionButton(
        _ title: String,
        destructive: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(destructive ? .volvoError : .volvoAccent)
            .font(.caption)
            .disabled(disabled || (destructive && viewModel.readOnly))
    }

    private func performClear(_ target: ClearTarget) {
        switch target {
        case .obd: viewModel.clear()
        case .ecm: viewModel.clearEcm()
        case .cem: viewModel.clearCem()
        }
    }

    private var dtcListCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("Wynik"))
                .font(.headline)
            if viewModel.lastDtc.isEmpty {
                Text(L10n.t("Brak odczytanych błędów"))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
            } else {
                ForEach(viewModel.lastDtc) { dtc in
                    Link(destination: googleSearchURL(for: dtc.code)) {
                        HStack(alignment: .top, spacing: 8) {
                            Text(dtc.code)
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(Color.volvoAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dtc.description)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.volvoOnSurface)
                                Text("\(dtc.module) · \(dtc.status)")
                                    .font(.caption)
                                    .foregroundStyle(Color.volvoMuted)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .padding(8)
                    .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func googleSearchURL(for code: String) -> URL {
        let query = "OBD2 \(code)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? code
        return URL(string: "https://www.google.com/search?q=\(query)")!
    }

    private var freezeFrameCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("Freeze frame"))
                .font(.headline)
            Button(L10n.t("Odczytaj freeze frame")) { viewModel.loadFreezeFrame() }
                .buttonStyle(.bordered)
            if !viewModel.freezeFrame.isEmpty {
                Text(viewModel.freezeFrame)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color.volvoMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}
