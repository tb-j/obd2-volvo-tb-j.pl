import Foundation
import CoreBluetooth
import Combine

enum BluetoothError: LocalizedError {
    case bluetoothUnavailable
    case notConnected
    case writeCharacteristicMissing
    case timeout

    var errorDescription: String? {
        switch self {
        case .bluetoothUnavailable: return "Bluetooth jest niedostępny"
        case .notConnected: return "Brak połączenia z adapterem"
        case .writeCharacteristicMissing: return "Brak charakterystyki zapisu BLE"
        case .timeout: return "Przekroczono czas oczekiwania na odpowiedź"
        }
    }
}

@MainActor
final class BluetoothTransport: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "FFF0")
    static let writeUUID = CBUUID(string: "FFF1")
    static let notifyUUID = CBUUID(string: "FFF2")

    @Published var connectionState: ConnectionState = .disconnected
    @Published var discoveredPeripherals: [CBPeripheral] = []
    @Published var connectedPeripheralName: String?
    @Published var console: [ConsoleEntry] = []
    @Published var isMonitoring = false
    @Published var isBluetoothAvailable = false

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var lastPeripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?
    private var autoReconnect = true
    private var autoConnectMode = false
    private var notifySubscriptionRequested = false
    private var autoConnectStopTask: Task<Void, Never>?
    private let defaults = UserDefaults.standard
    private let lastIdentifierKey = "volvo_p3.last_peripheral"

    private final class Pending {
        let command: STNCommand
        var buffer = ""
        let continuation: CheckedContinuation<Result<String, Error>, Never>
        var timeoutTask: Task<Void, Never>?

        init(command: STNCommand, continuation: CheckedContinuation<Result<String, Error>, Never>) {
            self.command = command
            self.continuation = continuation
        }
    }

    private var queue: [Pending] = []
    private var current: Pending?
    private var monitorTask: Task<Void, Never>?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    var bluetoothAvailable: Bool { central.state == .poweredOn }

    var connectedPeripheralIdentifier: UUID? { peripheral?.identifier }

    var hasRememberedPeripheral: Bool {
        defaults.string(forKey: lastIdentifierKey).flatMap(UUID.init(uuidString:)) != nil
    }

    func startScan() {
        discoveredPeripherals.removeAll()
        console.removeAll()
        guard central.state == .poweredOn else {
            log(.system, "Włącz Bluetooth, aby skanować")
            return
        }
        log(.system, "Skanuję urządzenia BLE (wszystkie, bez filtra usług)...")
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
    }

    func stopScan() {
        central.stopScan()
    }

    func clearScanHistory() {
        discoveredPeripherals.removeAll()
        console.removeAll()
        defaults.removeObject(forKey: lastIdentifierKey)
        log(.system, "Wyczyszczono listę urządzeń, dziennik i zapamiętany adapter")
    }

    func connect(_ target: CBPeripheral) {
        stopScan()
        autoConnectStopTask?.cancel()
        autoConnectStopTask = nil
        guard central.state == .poweredOn else {
            log(.system, "Nie można połączyć — Bluetooth jest wyłączony")
            connectionState = .disconnected
            return
        }
        peripheral = target
        lastPeripheral = target
        autoReconnect = true
        notifySubscriptionRequested = false
        connectionState = .connecting
        log(.system, "Łączenie z \(target.name ?? "bez nazwy") (\(target.identifier.uuidString))...")
        central.connect(target, options: nil)
    }

    func rememberSuccessfulPeripheral(_ identifier: UUID) {
        defaults.set(identifier.uuidString, forKey: lastIdentifierKey)
    }

    func disconnect() {
        autoReconnect = false
        autoConnectMode = false
        autoConnectStopTask?.cancel()
        autoConnectStopTask = nil
        monitorTask?.cancel()
        monitorTask = nil
        isMonitoring = false
        if let peripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        writeCharacteristic = nil
        notifyCharacteristic = nil
        connectedPeripheralName = nil
        notifySubscriptionRequested = false

        current?.timeoutTask?.cancel()
        current?.continuation.resume(returning: .failure(BluetoothError.notConnected))
        current = nil
        for pending in queue {
            pending.timeoutTask?.cancel()
            pending.continuation.resume(returning: .failure(BluetoothError.notConnected))
        }
        queue.removeAll()
        connectionState = .disconnected
        log(.system, "Rozłączono")
    }

    func send(at command: String, timeoutMs: UInt64 = 1500, endMarker: Character = ">") async -> Result<String, Error> {
        await send(STNCommand(payload: command, endMarker: endMarker, timeoutMs: timeoutMs))
    }

    func send(_ command: STNCommand) async -> Result<String, Error> {
        guard connectionState == .connected, writeCharacteristic != nil else {
            return .failure(BluetoothError.notConnected)
        }
        return await withCheckedContinuation { continuation in
            queue.append(Pending(command: command, continuation: continuation))
            drain()
        }
    }

    func startMonitor() -> Bool {
        guard connectionState == .connected, monitorTask == nil else { return false }
        isMonitoring = true
        log(.system, "Nasłuch ATMA włączony (MS-CAN)")
        monitorTask = Task { [weak self] in
            _ = await self?.send(STNCommand(payload: "ATMA", endMarker: ">", timeoutMs: 3_600_000))
            self?.isMonitoring = false
            self?.monitorTask = nil
            self?.log(.system, "Nasłuch zatrzymany")
        }
        return true
    }

    func startScanAndAutoConnect() {
        discoveredPeripherals.removeAll()
        guard central.state == .poweredOn else {
            log(.system, "Włącz Bluetooth, aby połączyć się automatycznie")
            return
        }
        if connectionState == .connected || connectionState == .connecting {
            log(.system, "Połączenie jest już nawiązywane lub aktywne")
            return
        }
        guard hasRememberedPeripheral else {
            log(.system, "Brak zapamiętanego adaptera — wybierz urządzenie z listy")
            startScan()
            return
        }
        autoConnectStopTask?.cancel()
        autoConnectMode = true
        log(.system, "Wyszukuję zapamiętany adapter i łączę automatycznie...")
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        autoConnectStopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard let self, self.autoConnectMode else { return }
            self.autoConnectMode = false
            self.central.stopScan()
            self.log(.system, "Nie znaleziono adaptera vLinker MC+ w ciągu 15 s — sprawdź zasilanie adaptera i spróbuj ponownie")
        }
    }

    func stopMonitor() {
        guard isMonitoring, let peripheral, let writeCharacteristic else { return }
        if let data = "\r".data(using: .ascii) {
            peripheral.writeValue(data, for: writeCharacteristic, type: .withoutResponse)
        }
    }

    private func drain() {
        guard current == nil, !queue.isEmpty else { return }
        let next = queue.removeFirst()
        current = next
        guard let peripheral, let writeCharacteristic else {
            completeCurrent(.failure(BluetoothError.writeCharacteristicMissing))
            return
        }

        log(.tx, next.command.payload)
        if let data = "\(next.command.payload)\r".data(using: .ascii) {
            peripheral.writeValue(data, for: writeCharacteristic, type: next.command.writeType)
        }

        let timeoutNs = next.command.timeoutMs * 1_000_000
        next.timeoutTask = Task { [weak self, weak next] in
            try? await Task.sleep(nanoseconds: timeoutNs)
            guard let self, let next, self.current === next else { return }
            self.completeCurrent(.failure(BluetoothError.timeout))
        }
    }

    private func completeCurrent(_ result: Result<String, Error>) {
        guard let current else { return }
        current.timeoutTask?.cancel()
        current.continuation.resume(returning: result)
        self.current = nil
        drain()
    }

    func log(_ direction: ConsoleDirection, _ text: String) {
        console.append(ConsoleEntry(direction: direction, text: text))
        if console.count > 400 {
            console.removeFirst(console.count - 400)
        }
    }

    private func describe(_ error: Error?) -> String {
        guard let error else { return "brak błędu" }
        let nsError = error as NSError
        return "\(nsError.domain) \(nsError.code): \(nsError.localizedDescription)"
    }

    private func handleIncoming(_ text: String) {
        if let current {
            current.buffer += text
            log(.rx, text)
            if text.contains(current.command.endMarker) {
                completeCurrent(.success(current.buffer.trimmingCharacters(in: .whitespacesAndNewlines)))
            }
        } else {
            log(.rx, text)
        }
    }
}

extension BluetoothTransport: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isBluetoothAvailable = central.state == .poweredOn
        let stateName: String
        switch central.state {
        case .unknown: stateName = "nieznany"
        case .resetting: stateName = "resetowanie"
        case .unsupported: stateName = "nieobsługiwany na tym urządzeniu"
        case .unauthorized: stateName = "brak uprawnień"
        case .poweredOff: stateName = "wyłączony"
        case .poweredOn: stateName = "włączony"
        @unknown default: stateName = "nieznany"
        }
        log(.system, "Stan Bluetooth: \(stateName)")
        if central.state != .poweredOn {
            autoConnectMode = false
            autoConnectStopTask?.cancel()
            autoConnectStopTask = nil
            central.stopScan()
            connectionState = .disconnected
            if central.state == .unauthorized {
                log(.system, "Brak zgody na Bluetooth — sprawdź Ustawienia > Prywatność > Bluetooth")
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        if !discoveredPeripherals.contains(where: { $0.identifier == peripheral.identifier }) {
            discoveredPeripherals.append(peripheral)
            let advertisedServices = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?
                .map(\.uuidString)
                .joined(separator: ", ") ?? "brak"
            log(.system, "Znaleziono: \(advertisedName ?? peripheral.name ?? "bez nazwy"), RSSI \(RSSI) dBm, usługi: \(advertisedServices)")
        }
        if autoConnectMode {
            let stored = defaults.string(forKey: lastIdentifierKey).flatMap(UUID.init(uuidString:))
            if let stored, peripheral.identifier == stored {
                autoConnectMode = false
                autoConnectStopTask?.cancel()
                autoConnectStopTask = nil
                log(.system, "Automatyczne łączenie z \(peripheral.name ?? advertisedName ?? "adapterem")")
                connect(peripheral)
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        self.peripheral = peripheral
        connectedPeripheralName = peripheral.name
        peripheral.delegate = self
        notifySubscriptionRequested = false
        log(.system, "Połączono BLE z \(peripheral.name ?? "bez nazwy") (\(peripheral.identifier.uuidString)), pobieram usługi...")
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectionState = .disconnected
        log(.system, "Nie udało się połączyć z \(peripheral.name ?? "adapterem"): \(describe(error))")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if self.peripheral?.identifier == peripheral.identifier {
            self.peripheral = nil
            writeCharacteristic = nil
            notifyCharacteristic = nil
            connectedPeripheralName = nil
            notifySubscriptionRequested = false
            connectionState = .disconnected
            if let error {
                log(.system, "Połączenie zostało zerwane: \(describe(error))")
            } else {
                log(.system, "Połączenie utracone")
            }
            if autoReconnect, let last = lastPeripheral {
                log(.system, "Automatyczne ponowne łączenie za 1,5 s...")
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard let self, self.autoReconnect, self.connectionState != .connected else { return }
                    self.connectionState = .connecting
                    self.central.connect(last, options: nil)
                }
            }
        }
    }
}

extension BluetoothTransport: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            log(.system, "Błąd pobierania usług: \(describe(error))")
            return
        }
        let services = (peripheral.services ?? []).map { $0.uuid.uuidString }
        log(.system, "Usługi BLE: \(services.isEmpty ? "brak" : services.joined(separator: ", "))")
        if let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) {
            log(.system, "Wykryto usługę \(service.uuid.uuidString), pobieram charakterystyki \(Self.writeUUID.uuidString) i \(Self.notifyUUID.uuidString)...")
            peripheral.discoverCharacteristics([Self.writeUUID, Self.notifyUUID], for: service)
        } else {
            log(.system, "Nie znaleziono usługi \(Self.serviceUUID.uuidString), sprawdzam wszystkie charakterystyki...")
            for service in peripheral.services ?? [] {
                peripheral.discoverCharacteristics(nil, for: service)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error {
            log(.system, "Błąd pobierania charakterystyk: \(describe(error))")
            return
        }
        let characteristics = (service.characteristics ?? []).map { $0.uuid.uuidString }
        log(.system, "Charakterystyki \(service.uuid.uuidString): \(characteristics.isEmpty ? "brak" : characteristics.joined(separator: ", "))")
        for characteristic in service.characteristics ?? [] {
            let properties = characteristic.properties
            let canWrite = properties.contains(.write) || properties.contains(.writeWithoutResponse)
            if characteristic.uuid == Self.writeUUID || (writeCharacteristic == nil && canWrite) {
                writeCharacteristic = characteristic
                log(.system, "Charakterystyka zapisu: \(characteristic.uuid.uuidString) (\(canWrite ? "write" : "brak write"))")
            }
            if characteristic.uuid == Self.notifyUUID || (notifyCharacteristic == nil && properties.contains(.notify)) {
                notifyCharacteristic = characteristic
                log(.system, "Charakterystyka powiadomień: \(characteristic.uuid.uuidString)")
            }
        }
        if writeCharacteristic == nil {
            log(.system, "Brak charakterystyki zapisu (szukano \(Self.writeUUID.uuidString) lub write/writeWithoutResponse)")
        }
        if notifyCharacteristic == nil {
            log(.system, "Brak charakterystyki powiadomień (szukano \(Self.notifyUUID.uuidString) lub notify)")
        }
        if writeCharacteristic != nil, let notify = notifyCharacteristic, !notifySubscriptionRequested {
            notifySubscriptionRequested = true
            peripheral.setNotifyValue(true, for: notify)
            log(.system, "Czekam na aktywację powiadomień \(notify.uuid.uuidString)...")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == notifyCharacteristic?.uuid else { return }
        if let error {
            log(.system, "Subskrypcja powiadomień \(characteristic.uuid.uuidString) nie powiodła się: \(describe(error))")
        } else if characteristic.isNotifying {
            log(.system, "Subskrypcja powiadomień \(characteristic.uuid.uuidString) aktywna")
            if writeCharacteristic != nil && connectionState == .connecting {
                connectionState = .connected
                log(.system, "Połączono i skonfigurowano \(peripheral.name ?? "urządzenie BLE")")
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == notifyCharacteristic?.uuid else { return }
        guard let data = characteristic.value,
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
            return
        }
        handleIncoming(text)
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            log(.system, "Błąd zapisu \(characteristic.uuid.uuidString): \(describe(error))")
        }
    }
}
