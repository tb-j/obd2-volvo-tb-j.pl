import Foundation
import Combine

@MainActor
final class SnifferViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var console: [ConsoleEntry] = []
    @Published var isMonitoring = false
    @Published var isScanningDids = false
    @Published var config = WebastoCommandConfig()

    private var cancellables = Set<AnyCancellable>()

    init(repository: VolvoP3Repository) {
        self.repository = repository
        repository.$console.assign(to: &$console)
        repository.transport.$isMonitoring.assign(to: &$isMonitoring)
        repository.settings.$config.assign(to: &$config)
    }

    func send(_ command: String) {
        Task { await repository.sendRaw(command) }
    }

    func readCemDid(_ did: String) {
        Task { await repository.readCemDid(did) }
    }

    func readCpmDid(_ did: String) {
        Task { await repository.readCpmDid(did) }
    }

    func readEcmDid(_ did: String) {
        Task { await repository.readEcmDid(did) }
    }

    func toggleMonitor() {
        Task { await repository.toggleMonitor() }
    }

    func scanCemDids() {
        Task {
            isScanningDids = true
            await repository.scanCemDids()
            isScanningDids = false
        }
    }

    func scanCpmDids() {
        Task {
            isScanningDids = true
            await repository.scanCpmDids()
            isScanningDids = false
        }
    }

    func scanEcmDids() {
        Task {
            isScanningDids = true
            await repository.scanEcmDids()
            isScanningDids = false
        }
    }

    func save(_ config: WebastoCommandConfig) {
        repository.settings.config = config
    }
}
