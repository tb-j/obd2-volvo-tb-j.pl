import Foundation
import Combine

@MainActor
final class DiagnosticsViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var lastDtc: [DtcEntry] = []
    @Published var message = ""
    @Published var freezeFrame = ""
    @Published var connectionState: ConnectionState = .disconnected
    @Published var readOnly = true
    @Published var isFullScanning = false

    var modules: [DiagnosticModule] { DiagnosticModule.supported }

    private var cancellables = Set<AnyCancellable>()

    init(repository: VolvoP3Repository) {
        self.repository = repository
        repository.$lastDtc.assign(to: &$lastDtc)
        repository.$lastDiagnosticMessage.assign(to: &$message)
        repository.$connectionState.assign(to: &$connectionState)
        repository.settings.$safetySettings
            .map(\.readOnlyMode)
            .assign(to: &$readOnly)
    }

    func readCurrent() { Task { await repository.readObdDtc(pending: false) } }
    func readPending() { Task { await repository.readObdDtc(pending: true) } }
    func clear() { Task { await repository.clearObdDtc() } }
    func runFullDiagnostics() {
        guard !isFullScanning else { return }
        isFullScanning = true
        repository.lastDiagnosticMessage = L10n.t("Pełna diagnostyka w toku…")
        Task {
            await repository.runFullDiagnostics()
            isFullScanning = false
        }
    }
    func readModule(_ module: DiagnosticModule) {
        Task { await repository.readModuleDtcAuto(module: module.header, label: module.name) }
    }
    func readEcm() { Task { await repository.readModuleDtc(module: "7E0", bus: .hsCan) } }
    func readCem() { Task { await repository.readModuleDtc(module: "726", bus: .hsCan) } }
    func clearEcm() { Task { await repository.clearModuleDtc(module: "7E0", bus: .hsCan) } }
    func clearCem() { Task { await repository.clearModuleDtc(module: "726", bus: .hsCan) } }
    func loadFreezeFrame() { Task { freezeFrame = await repository.readFreezeFrame() } }
}
