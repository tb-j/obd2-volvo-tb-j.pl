import Foundation
import CoreBluetooth
import Combine

@MainActor
final class DashboardViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var connectionState: ConnectionState = .disconnected
    @Published var telemetry = TelemetryData()
    @Published var activeBus: ActiveBus = .none
    @Published var discoveredPeripherals: [CBPeripheral] = []
    @Published var isBluetoothAvailable = false
    @Published var connectedPeripheralName: String?
    @Published var console: [ConsoleEntry] = []
    @Published var isAutoConnecting = false

    private var cancellables = Set<AnyCancellable>()
    private var autoConnectTask: Task<Void, Never>?

    init(repository: VolvoP3Repository) {
        self.repository = repository

        repository.$connectionState.assign(to: &$connectionState)
        repository.$telemetry.assign(to: &$telemetry)
        repository.$activeBus.assign(to: &$activeBus)
        repository.transport.$discoveredPeripherals.assign(to: &$discoveredPeripherals)
        repository.transport.$isBluetoothAvailable.assign(to: &$isBluetoothAvailable)
        repository.transport.$connectedPeripheralName.assign(to: &$connectedPeripheralName)
        repository.$console.assign(to: &$console)
    }

    func startScan() { repository.startScan() }
    func stopScan() { repository.stopScan() }
    func clearScanHistory() { repository.clearScanHistory() }

    func scanAndAutoConnect() {
        guard autoConnectTask == nil else { return }
        isAutoConnecting = true
        autoConnectTask = Task { [weak self] in
            guard let self else { return }
            await self.repository.scanAndAutoConnect()
            isAutoConnecting = false
            autoConnectTask = nil
        }
    }

    func connect(_ peripheral: CBPeripheral) {
        autoConnectTask?.cancel()
        autoConnectTask = nil
        isAutoConnecting = false
        Task { await repository.connectAndInitialize(peripheral) }
    }

    func disconnect() {
        autoConnectTask?.cancel()
        autoConnectTask = nil
        isAutoConnecting = false
        repository.disconnect()
    }
}
