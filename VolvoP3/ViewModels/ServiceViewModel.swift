import Foundation
import Combine

@MainActor
final class ServiceViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var alertSettings = AlertSettings()
    @Published var dpfConfig = DpfConfig()
    @Published var dpf = DpfData()
    @Published var alertEvents: [AlertEvent] = []
    @Published var sriCommand = ""
    @Published var vehicleProfile = VehicleProfile()
    @Published var safetySettings = SafetySettings()

    private var cancellables = Set<AnyCancellable>()

    init(repository: VolvoP3Repository) {
        self.repository = repository
        repository.settings.$alertSettings.assign(to: &$alertSettings)
        repository.settings.$dpfConfig.assign(to: &$dpfConfig)
        repository.settings.$sriCommand.assign(to: &$sriCommand)
        repository.settings.$vehicleProfile.assign(to: &$vehicleProfile)
        repository.settings.$safetySettings.assign(to: &$safetySettings)
        repository.$dpf.assign(to: &$dpf)
        repository.$alertEvents.assign(to: &$alertEvents)
    }

    func saveAlerts(_ settings: AlertSettings) {
        repository.settings.alertSettings = settings
    }

    func saveDpf(_ config: DpfConfig) {
        repository.settings.dpfConfig = config
    }

    func saveSri(_ command: String) {
        repository.settings.sriCommand = command
    }

    func saveVehicle(_ profile: VehicleProfile) {
        repository.settings.vehicleProfile = profile
    }

    func saveSafety(_ settings: SafetySettings) {
        repository.settings.safetySettings = settings
    }

    func readDpf() {
        Task { await repository.readDpf() }
    }
}
