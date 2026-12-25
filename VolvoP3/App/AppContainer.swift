import Foundation
import Combine

@MainActor
final class AppContainer: ObservableObject {
    static let shared = AppContainer()

    let settings: SettingsRepository
    let transport: BluetoothTransport
    let driver: StnProtocolDriver
    let repository: VolvoP3Repository
    let dashboardVM: DashboardViewModel
    let liveVM: LiveDataViewModel
    let snifferVM: SnifferViewModel
    let diagnosticsVM: DiagnosticsViewModel
    let codingVM: CodingViewModel
    let serviceVM: ServiceViewModel

    init() {
        let settings = SettingsRepository()
        let transport = BluetoothTransport()
        let driver = StnProtocolDriver(transport: transport)
        let repository = VolvoP3Repository(driver: driver, settings: settings)

        self.settings = settings
        self.transport = transport
        self.driver = driver
        self.repository = repository
        self.dashboardVM = DashboardViewModel(repository: repository)
        self.liveVM = LiveDataViewModel(repository: repository)
        self.snifferVM = SnifferViewModel(repository: repository)
        self.diagnosticsVM = DiagnosticsViewModel(repository: repository)
        self.codingVM = CodingViewModel(repository: repository)
        self.serviceVM = ServiceViewModel(repository: repository)
    }
}
