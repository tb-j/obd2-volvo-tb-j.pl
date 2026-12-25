import Foundation
import CoreBluetooth
import Combine
import UserNotifications

private enum ModuleDtcReadResult {
    case entries([DtcEntry])
    case noResponse
}

@MainActor
final class VolvoP3Repository: ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var telemetry = TelemetryData()
    @Published var activeBus: ActiveBus = .none
    @Published var console: [ConsoleEntry] = []
    @Published var dpf = DpfData()
    @Published var alertEvents: [AlertEvent] = []
    @Published var isRecording = false
    @Published var isTripPaused = false
    @Published var hasTripData = false
    @Published var lastDtc: [DtcEntry] = []
    @Published var lastDiagnosticMessage = ""

    let driver: StnProtocolDriver
    let settings: SettingsRepository
    let transport: BluetoothTransport

    private var cancellables = Set<AnyCancellable>()
    private var pollingTask: Task<Void, Never>?
    private var commandInProgress = false
    private var tripBuffer: [TripSample] = []
    private var pollCounter = 0
    private var supportedPids: Set<UInt8>?
    private var lastLowVoltageAlert = Date.distantPast
    private var lastHighCoolantAlert = Date.distantPast

    init(driver: StnProtocolDriver, settings: SettingsRepository) {
        self.driver = driver
        self.settings = settings
        self.transport = driver.transport

        transport.$connectionState.assign(to: &$connectionState)
        transport.$connectionState
            .dropFirst()
            .sink { [weak self] state in
                guard let self, state == .disconnected else { return }
                self.clearLiveTelemetry()
            }
            .store(in: &cancellables)
        transport.$console.assign(to: &$console)
    }

    var isBluetoothAvailable: Bool { transport.bluetoothAvailable }
    var discoveredPeripherals: [CBPeripheral] { transport.discoveredPeripherals }
    var isMonitoring: Bool { transport.isMonitoring }

    func startScan() { transport.startScan() }
    func stopScan() { transport.stopScan() }
    func clearScanHistory() { transport.clearScanHistory() }

    func scanAndAutoConnect() async {
        if connectionState == .connected {
            startPolling()
            return
        }
        guard transport.hasRememberedPeripheral else {
            transport.log(.system, "Brak zapamiętanego adaptera — wybierz urządzenie z listy")
            transport.startScan()
            return
        }
        transport.startScanAndAutoConnect()

        for _ in 0..<80 {
            if connectionState == .connected { break }
            if Task.isCancelled {
                transport.stopScan()
                return
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        transport.stopScan()

        guard connectionState == .connected else {
            transport.log(.system, "Timeout: nie połączono automatycznie z adapterem w ciągu 16 s")
            return
        }

        await initializeAndStartPolling()
    }

    func connectAndInitialize(_ peripheral: CBPeripheral) async {
        transport.log(.system, "Rozpoczynam łączenie i inicjalizację adaptera...")
        transport.connect(peripheral)
        for _ in 0..<60 {
            if connectionState == .connected { break }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        guard connectionState == .connected else {
            transport.log(.system, "Timeout: nie połączono z adapterem w ciągu 12 s — sprawdź dziennik powyżej")
            transport.disconnect()
            return
        }

        await initializeAndStartPolling()
    }

    private func initializeAndStartPolling() async {
        guard connectionState == .connected else { return }
        transport.log(.system, "Inicjalizuję adapter (ATZ, ATE0, ATL0, ATS0, ATH1, ATCAF1)...")
        let initResult = await driver.initAdapter()
        switch initResult {
        case .success:
            if let identifier = transport.connectedPeripheralIdentifier {
                transport.rememberSuccessfulPeripheral(identifier)
            }
            await refreshSupportedPids()
            guard connectionState == .connected else { return }
            transport.log(.system, "Adapter gotowy, uruchamiam odczyt telemetrii")
            startPolling()
        case .failure(let error):
            transport.log(.system, "Inicjalizacja adaptera nie powiodła się: \(error.localizedDescription)")
            transport.log(.system, "Adapter nie odpowiada jak urządzenie ELM/STN — rozłączam")
            transport.disconnect()
        }
    }

    func disconnect() {
        stopPolling()
        clearLiveTelemetry()
        transport.disconnect()
    }

    func startPolling(intervalMs: UInt64 = 1000) {
        guard pollingTask == nil else { return }
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.commandInProgress && !self.transport.isMonitoring {
                    await self.pollOnce()
                }
                try? await Task.sleep(nanoseconds: intervalMs * 1_000_000)
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func toggleMonitor() async {
        if transport.isMonitoring {
            transport.stopMonitor()
            return
        }
        _ = await driver.switchToMsCan()
        activeBus = .msCan
        _ = transport.startMonitor()
    }

    func sendRaw(_ command: String) async {
        commandInProgress = true
        defer { commandInProgress = false }
        if transport.isMonitoring {
            transport.stopMonitor()
        }
        _ = await transport.send(at: command, timeoutMs: 2000)
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if trimmed.hasPrefix("STP") || trimmed == "ATZ" || trimmed == "ATWS" || trimmed == "ATD" {
            _ = await driver.applyFormatting()
        }
    }

    func readModuleDid(_ did: String, header: String, label: String, bus: ActiveBusKind = .hsCan) async {
        guard connectionState == .connected else {
            transport.log(.system, "Odczyt DID wymaga połączenia z adapterem")
            return
        }
        commandInProgress = true
        defer { commandInProgress = false }

        if transport.isMonitoring {
            transport.stopMonitor()
        }
        await withBus(bus)
        _ = await driver.setHeader(header)

        let result = await driver.readUds(did, timeoutMs: 1200)
        switch result {
        case .success(let raw):
            transport.log(.system, "\(label) DID \(did) -> \(raw.trimmingCharacters(in: .whitespacesAndNewlines))")
        case .failure(let error):
            transport.log(.system, "\(label) DID \(did) -> \(error.localizedDescription)")
        }
    }

    func readCemDid(_ did: String) async {
        await readModuleDid(did, header: "726", label: "CEM")
    }

    func readCpmDid(_ did: String) async {
        await readModuleDidAuto(did, header: "7E3", label: "CPM")
    }

    private func readModuleDidAuto(_ did: String, header: String, label: String) async {
        guard connectionState == .connected else {
            transport.log(.system, "Odczyt DID wymaga połączenia z adapterem")
            return
        }
        commandInProgress = true
        defer { commandInProgress = false }

        if transport.isMonitoring {
            transport.stopMonitor()
        }

        let cleanDid = did.trimmingCharacters(in: .whitespacesAndNewlines)
        for bus in [ActiveBusKind.hsCan, .msCan] {
            await withBus(bus)
            if case .failure = await driver.setHeader(header) {
                continue
            }
            let result = await driver.readUds(cleanDid, timeoutMs: 1200)
            if case .success(let raw) = result {
                let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if Self.hasModuleResponse(raw) {
                    transport.log(.system, "\(label) DID \(cleanDid) -> \(cleaned)")
                    return
                }
            }
        }
        transport.log(.system, "\(label) DID \(cleanDid) -> brak odpowiedzi na HS-CAN i MS-CAN")
    }

    private static func hasModuleResponse(_ raw: String) -> Bool {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return false }
        return !cleaned.contains("NO DATA")
            && !cleaned.contains("CAN ERROR")
            && !cleaned.contains("STOPPED")
    }

    private func pollOnce() async {
        pollCounter += 1
        let readExtended = pollCounter % 2 == 0
        var snapshot = telemetry
        snapshot.lastUpdated = Date()

        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader(settings.config.header)

        if case .success(let value) = await driver.readVoltage() {
            snapshot.voltage = value
        }

        let statusResult = await driver.readUds(settings.config.statusDid, timeoutMs: 900)
        if case .success(let value) = statusResult {
            snapshot.webastoStatus = decodeWebasto(value)
        }

        _ = await driver.setHeader("726")
        if let socDid = settings.config.batterySocDid, !socDid.trimmingCharacters(in: .whitespaces).isEmpty {
            let socResult = await driver.readUds(socDid, timeoutMs: 900)
            if case .success(let value) = socResult {
                snapshot.batterySocPct = parseBatterySoc(value)
            }
        }

        let batteryCurrentResult = await driver.readUds("40 90", timeoutMs: 900)
        if case .success(let value) = batteryCurrentResult {
            snapshot.batteryCurrentA = parseBatteryCurrent(value)
        }

        _ = await driver.setHeader("7DF")

        if let coolant = (await readPid(0x05))?.first {
            snapshot.coolantTempC = Double(Int(coolant) - 40)
        }
        if let bytes = await readPid(0x0C), bytes.count >= 2 {
            snapshot.rpm = ((Int(bytes[0]) << 8) | Int(bytes[1])) / 4
        }
        if let outside = (await readPid(0x46))?.first {
            snapshot.outsideTempC = Double(Int(outside) - 40)
        }
        if let fuel = (await readPid(0x2F))?.first {
            snapshot.fuelLevelPct = Double(fuel) * 100.0 / 255.0
        }
        if let load = (await readPid(0x04))?.first {
            snapshot.engineLoadPct = Double(load) * 100.0 / 255.0
        }
        if let speed = (await readPid(0x0D))?.first {
            snapshot.speedKmh = Int(speed)
        }

        if readExtended {
            await readExtendedParameters(into: &snapshot)
        }

        if snapshot.outsideTempC == nil, let intake = snapshot.intakeTempC {
            snapshot.outsideTempC = intake
        }

        telemetry = snapshot
        evaluateAlerts(snapshot)

        if isRecording && !isTripPaused {
            tripBuffer.append(
                TripSample(
                    time: snapshot.lastUpdated,
                    voltage: snapshot.voltage,
                    coolantTempC: snapshot.coolantTempC,
                    rpm: snapshot.rpm,
                    speedKmh: snapshot.speedKmh
                )
            )
            hasTripData = true
            if tripBuffer.count > 20_000 {
                tripBuffer.removeFirst(tripBuffer.count - 20_000)
            }
        }
    }

    private func readExtendedParameters(into snapshot: inout TelemetryData) async {
        if let intake = (await readPid(0x0F))?.first {
            snapshot.intakeTempC = Double(Int(intake) - 40)
        }
        if let oilTemp = (await readPid(0x5C))?.first {
            snapshot.oilTempC = Double(Int(oilTemp) - 40)
        }
        if let mapKpa = (await readPid(0x0B))?.first {
            snapshot.mapKpa = Double(mapKpa)
        }
        if let bytes = await readPid(0x10), bytes.count >= 2 {
            snapshot.mafGs = Double((Int(bytes[0]) << 8) | Int(bytes[1])) / 100.0
        }
        if let throttle = (await readPid(0x11))?.first {
            snapshot.throttlePct = Double(throttle) * 100.0 / 255.0
        }
        if let baro = (await readPid(0x33))?.first {
            snapshot.baroKpa = Double(baro)
        }

        if let bytes = await readPid(0x0A), bytes.count >= 2 {
            snapshot.fuelPressureKpa = Double((Int(bytes[0]) << 8) | Int(bytes[1])) * 3.0
        }
        if let bytes = await readPid(0x23), bytes.count >= 2 {
            snapshot.fuelRailPressureKpa = Double((Int(bytes[0]) << 8) | Int(bytes[1])) * 10.0
        }
        if let egr = (await readPid(0x2C))?.first {
            snapshot.egrPct = Double(egr) * 100.0 / 255.0
        }

        if let bytes = await readPid(0x78), bytes.count >= 2 {
            snapshot.egt1C = Double((Int(bytes[0]) << 8) | Int(bytes[1])) / 10.0 - 40.0
        }
        if let bytes = await readPid(0x79), bytes.count >= 2 {
            snapshot.egt2C = Double((Int(bytes[0]) << 8) | Int(bytes[1])) / 10.0 - 40.0
        }

        if let accelerator = (await readPid(0x5A))?.first {
            snapshot.acceleratorPedalPct = Double(accelerator) * 100.0 / 255.0
        }
        if let torque = (await readPid(0x62))?.first {
            snapshot.torquePct = Double(Int(torque)) - 125.0
        }
        if let bytes = await readPid(0x5E), bytes.count >= 2 {
            snapshot.engineFuelRateLph = Double((Int(bytes[0]) << 8) | Int(bytes[1])) * 0.05
        }
        if let timing = (await readPid(0x0E))?.first {
            snapshot.timingAdvanceDeg = Double(Int(timing)) / 2.0 - 64.0
        }
        if let bytes = await readPid(0x1F), bytes.count >= 2 {
            snapshot.runtimeSec = (Int(bytes[0]) << 8) | Int(bytes[1])
        }
        if let bytes = await readPid(0x21), bytes.count >= 2 {
            snapshot.distanceMilKm = (Int(bytes[0]) << 8) | Int(bytes[1])
        }
        if let bytes = await readPid(0x42), bytes.count >= 2 {
            snapshot.controlModuleVoltage = Double((Int(bytes[0]) << 8) | Int(bytes[1])) / 1000.0
        }
        if let stft = (await readPid(0x06))?.first {
            snapshot.shortFuelTrimPct = Double(Int(stft)) / 1.28 - 100.0
        }
        if let ltft = (await readPid(0x07))?.first {
            snapshot.longFuelTrimPct = Double(Int(ltft)) / 1.28 - 100.0
        }

        await readCustomDashboardParameters(into: &snapshot)
    }

    private func readCustomDashboardParameters(into snapshot: inout TelemetryData) async {
        let config = settings.dashboardConfig
        _ = await driver.setHeader("7E0")

        if let value = await readUdsScaled(config.egt1Did, scale: config.egtScale) {
            snapshot.egt1C = value
        }
        if let value = await readUdsScaled(config.egt2Did, scale: config.egtScale) {
            snapshot.egt2C = value
        }
        let dpf = settings.dpfConfig
        if !dpf.sootDid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let result = await driver.readUds(dpf.sootDid, timeoutMs: 900)
            if case .success(let raw) = result {
                snapshot.sootValue = parseDpfValue(raw, scale: dpf.sootScale, unit: dpf.sootUnit)
            }
        }
        if let value = await readUdsScaled(config.regenDistanceDid, scale: config.regenDistanceScale) {
            snapshot.regenDistanceKm = Int(value.rounded())
        }
        if let value = await readUdsScaled(config.frpRequestedDid, scale: config.frpRequestedScale) {
            snapshot.frpRequestedKpa = value
        }
        if let value = await readUdsScaled(config.mapRequestedDid, scale: config.mapRequestedScale) {
            snapshot.mapRequestedKpa = value
        }
        if let value = await readUdsScaled(config.egrActualDid, scale: config.egrActualScale) {
            snapshot.egrActualPct = value
        }

        var corrections: [Double] = []
        for did in [config.injectorDid1, config.injectorDid2, config.injectorDid3, config.injectorDid4] {
            if let value = await readUdsSignedScaled(did, scale: config.injectorScale) {
                corrections.append(value)
            }
        }
        if !corrections.isEmpty {
            snapshot.injectorCorrections = corrections
        }
    }

    private func udsData(_ raw: String) -> [UInt8]? {
        guard let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62) else {
            return nil
        }
        return Array(frame.bytes.dropFirst(index + 3))
    }

    private func udsUInt16(_ data: [UInt8]) -> Int? {
        if data.count >= 2 {
            return (Int(data[0]) << 8) | Int(data[1])
        }
        return data.first.map { Int($0) }
    }

    private func readUdsScaled(_ did: String, scale: Double) async -> Double? {
        let cleaned = did.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        guard case .success(let raw) = await driver.readUds(cleaned, timeoutMs: 900),
              let data = udsData(raw),
              let value = udsUInt16(data) else {
            return nil
        }
        return Double(value) * scale
    }

    private func readUdsSignedScaled(_ did: String, scale: Double) async -> Double? {
        let cleaned = did.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        guard case .success(let raw) = await driver.readUds(cleaned, timeoutMs: 900),
              let data = udsData(raw),
              let value = udsUInt16(data) else {
            return nil
        }
        let signed = Int16(bitPattern: UInt16(truncatingIfNeeded: value))
        return Double(signed) * scale
    }

    private func readPid(_ pid: UInt8, timeoutMs: UInt64 = 900) async -> [UInt8]? {
        if let supportedPids, !supportedPids.contains(pid) {
            return nil
        }
        let command = String(format: "01 %02X", pid)
        guard let response = try? await driver.send(at: command, timeoutMs: timeoutMs).get() else {
            return nil
        }
        return pidData(from: response, pid: pid)
    }

    private func pidData(from response: String, pid: UInt8) -> [UInt8]? {
        for frame in CanFrameParser.parseAll(response) {
            if let index = frame.bytes.firstIndex(of: 0x41),
               index + 1 < frame.bytes.count,
               frame.bytes[index + 1] == pid {
                return Array(frame.bytes.dropFirst(index + 2))
            }
        }
        return nil
    }

    private func clearLiveTelemetry() {
        telemetry = TelemetryData()
        activeBus = .none
        supportedPids = nil
    }

    private func refreshSupportedPids() async {
        guard connectionState == .connected else { return }

        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7DF")

        var foundPids = Set<UInt8>()
        let ranges: [(pid: UInt8, base: Int)] = [
            (0x00, 0x00),
            (0x20, 0x20),
            (0x40, 0x40),
            (0x60, 0x60)
        ]

        for range in ranges {
            let command = String(format: "01 %02X", range.pid)
            guard let response = try? await driver.send(at: command, timeoutMs: 1000).get(),
                  let data = pidData(from: response, pid: range.pid),
                  data.count >= 4 else {
                continue
            }
            foundPids.formUnion(Self.decodePidSupport(data, base: range.base))
        }

        if !foundPids.isEmpty {
            supportedPids = foundPids
            transport.log(.system, "Wykryto \(foundPids.count) obsługiwanych parametrów OBD (Mode 01)")
            let watchedPids: Set<UInt8> = [0x5C, 0x0A, 0x23, 0x78, 0x79, 0x06, 0x07]
            let unsupported = watchedPids.subtracting(foundPids)
            if !unsupported.isEmpty {
                let hexList = unsupported.sorted().map { String(format: "%02X", $0) }.joined(separator: ", ")
                transport.log(.system, "ECU nie raportuje wsparcia OBD dla PID: \(hexList)")
            }
        }
    }

    private static func decodePidSupport(_ data: [UInt8], base: Int) -> Set<UInt8> {
        var result = Set<UInt8>()
        for byteIndex in 0..<min(data.count, 4) {
            for bit in 0..<8 {
                let mask = UInt8(1 << (7 - bit))
                if data[byteIndex] & mask != 0 {
                    let pid = base + byteIndex * 8 + bit + 1
                    if pid <= Int(UInt8.max) {
                        result.insert(UInt8(pid))
                    }
                }
            }
        }
        return result
    }

    private func decodeWebasto(_ raw: String?) -> WebastoStatus {
        guard let raw,
              let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62) else {
            return .unknown
        }
        let value = frame.bytes.dropFirst(index + 3).first ?? 0

        // Status Volvo CEM/CPM kodowany na górnym nibblu (0x10–0xB0).
        switch value {
        case 0x10, 0x70: return .off
        case 0x20, 0xA0, 0xB0: return .starting
        case 0x30, 0x40, 0x60: return .running
        case 0x50, 0x90: return .coolingDown
        case 0x80: return .unknown
        default: break
        }

        // Zapis niskim nibblem (0=off, 1=start, 2=praca, 3=wygaszanie).
        switch value & 0x0F {
        case 0x00: return .off
        case 0x01: return .starting
        case 0x02: return .running
        case 0x03: return .coolingDown
        default: return value > 0 ? .running : .unknown
        }
    }

    private func parseBatterySoc(_ raw: String?) -> Double? {
        guard let raw,
              let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62) else {
            return nil
        }
        let data = Array(frame.bytes.dropFirst(index + 3))
        guard !data.isEmpty else { return nil }

        // Niektóre CEM zwracają 1 bajt (procent), inne 2 bajty (procent * 10).
        if data.count >= 2 {
            let raw16 = (Int(data[0]) << 8) | Int(data[1])
            if raw16 <= 1000 {
                return Double(raw16) / 10.0
            }
        }
        if data[0] <= 100 {
            return Double(data[0])
        }
        return nil
    }

    private func parseBatteryCurrent(_ raw: String?) -> Double? {
        guard let raw,
              let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62) else {
            return nil
        }
        let data = Array(frame.bytes.dropFirst(index + 3))
        guard data.count >= 2 else { return nil }
        let raw16 = (Int(data[0]) << 8) | Int(data[1])
        // Kodowanie CEM: prąd = raw / 16 - 512 (A)
        return Double(raw16) / 16.0 - 512.0
    }

    // MARK: - Diagnostyka

    func readObdDtc(pending: Bool) async {
        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7DF")
        let result = await driver.send(at: pending ? "07" : "03", timeoutMs: 2500)
        switch result {
        case .success(let raw):
            let entries = parseObdDtc(raw, pending: pending, module: "ECM (OBD)")
            lastDtc = entries
            lastDiagnosticMessage = entries.isEmpty ? "Brak błędów OBD" : "Odczytano \(entries.count) błędów"
            if !pending {
                checkNewDtc(entries)
            }
        case .failure(let error):
            lastDiagnosticMessage = error.localizedDescription
        }
    }

    func clearObdDtc() async {
        guard writeAllowed(message: &lastDiagnosticMessage) else { return }
        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7DF")
        let result = await driver.send(at: "04", timeoutMs: 2500)
        switch result {
        case .success:
            lastDiagnosticMessage = "Wysłano kasowanie błędów (Mode 04)"
        case .failure(let error):
            lastDiagnosticMessage = error.localizedDescription
        }
    }

    func readModuleDtc(module: String, bus: ActiveBusKind) async {
        await withBus(bus)
        _ = await driver.setHeader(module)
        let result = await driver.sendUds("19 02 08", timeoutMs: 2500)
        switch result {
        case .success(let raw):
            let entries = parseUdsDtc(raw, module: module)
            lastDtc = entries
            lastDiagnosticMessage = entries.isEmpty ? "Brak błędów w module \(module)" : "Odczytano \(entries.count) błędów"
        case .failure(let error):
            lastDiagnosticMessage = error.localizedDescription
        }
    }

    func readModuleDtcAuto(module: String, label: String) async {
        guard connectionState == .connected else {
            lastDiagnosticMessage = "Odczyt modułu wymaga połączenia z adapterem"
            return
        }
        commandInProgress = true
        defer { commandInProgress = false }

        if transport.isMonitoring {
            transport.stopMonitor()
        }

        switch await readModuleDtcResult(module: module, label: label) {
        case .entries(let entries):
            lastDtc = entries
            lastDiagnosticMessage = entries.isEmpty
                ? "Brak błędów w module \(label)"
                : "Odczytano \(entries.count) błędów w module \(label)"
        case .noResponse:
            lastDiagnosticMessage = "Moduł \(label) nie odpowiada na HS-CAN ani MS-CAN"
        }
    }

    func runFullDiagnostics() async {
        guard connectionState == .connected else {
            lastDiagnosticMessage = "Pełna diagnostyka wymaga połączenia z adapterem"
            return
        }
        commandInProgress = true
        defer { commandInProgress = false }

        if transport.isMonitoring {
            transport.stopMonitor()
        }

        var collected: [DtcEntry] = []

        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7DF")

        for pending in [false, true] {
            let result = await driver.send(at: pending ? "07" : "03", timeoutMs: 2500)
            switch result {
            case .success(let raw):
                let entries = parseObdDtc(raw, pending: pending, module: "ECM (OBD)")
                collected.append(contentsOf: entries)
                transport.log(.system, "Pełna diagnostyka: OBD \(pending ? "pending" : "bieżące") -> \(entries.count) błędów")
                if !pending {
                    checkNewDtc(entries)
                }
            case .failure(let error):
                transport.log(.system, "Pełna diagnostyka: OBD \(pending ? "pending" : "bieżące") -> \(error.localizedDescription)")
            }
        }

        for module in DiagnosticModule.supported {
            switch await readModuleDtcResult(module: module.header, label: module.name) {
            case .entries(let entries):
                collected.append(contentsOf: entries)
                transport.log(.system, "Pełna diagnostyka: \(module.name) -> \(entries.count) błędów")
            case .noResponse:
                transport.log(.system, "Pełna diagnostyka: \(module.name) -> brak odpowiedzi")
            }
        }

        let unique = dedupeAcrossModules(collected)
        lastDtc = unique
        lastDiagnosticMessage = unique.isEmpty
            ? "Pełna diagnostyka ukończona — brak błędów"
            : "Pełna diagnostyka ukończona — \(unique.count) błędów"
    }

    private func readModuleDtcResult(module: String, label: String) async -> ModuleDtcReadResult {
        for bus in [ActiveBusKind.hsCan, .msCan] {
            await withBus(bus)
            if case .failure = await driver.setHeader(module) {
                continue
            }
            let result = await driver.sendUds("19 02 08", timeoutMs: 2500)
            if case .success(let raw) = result, Self.hasModuleResponse(raw) {
                return .entries(parseUdsDtc(raw, module: label))
            }
        }
        return .noResponse
    }

    func clearModuleDtc(module: String, bus: ActiveBusKind) async {
        guard writeAllowed(message: &lastDiagnosticMessage) else { return }
        await withBus(bus)
        _ = await driver.setHeader(module)
        let result = await driver.sendUds("14 FF FF FF", timeoutMs: 2500)
        switch result {
        case .success:
            lastDiagnosticMessage = "Wysłano kasowanie błędów w module \(module)"
        case .failure(let error):
            lastDiagnosticMessage = error.localizedDescription
        }
    }

    func readFreezeFrame() async -> String {
        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7DF")
        return (try? await driver.send(at: "02 02", timeoutMs: 2500).get()) ?? "Brak danych freeze frame"
    }

    func scanModuleDids(
        header: String,
        label: String,
        bus: ActiveBusKind = .hsCan,
        quickDids: [String],
        ranges: [ClosedRange<Int>],
        timeoutMs: UInt64 = 350
    ) async -> Int {
        guard connectionState == .connected else {
            transport.log(.system, "Skan DID wymaga połączenia z adapterem")
            return 0
        }
        commandInProgress = true
        defer { commandInProgress = false }

        if transport.isMonitoring {
            transport.stopMonitor()
        }
        transport.log(.system, "Szybki test DID \(label): \(quickDids.joined(separator: ", "))")
        await withBus(bus)
        _ = await driver.setHeader(header)

        for did in quickDids {
            let result = await driver.readUds(did, timeoutMs: 600)
            if case .success(let raw) = result {
                transport.log(.system, "DID \(did) -> \(raw.trimmingCharacters(in: .whitespacesAndNewlines))")
            } else if case .failure = result {
                transport.log(.system, "DID \(did) -> brak odpowiedzi")
            }
        }

        transport.log(.system, "Skanuję DID \(label) (0x\(header)) po \(bus == .hsCan ? "HS-CAN" : "MS-CAN")...")
        var found = 0
        for range in ranges {
            for high in range {
                for low in 0x00...0xFF {
                    guard connectionState == .connected else {
                        transport.log(.system, "Skan DID przerwany — rozłączono adapter")
                        return found
                    }
                    let did = String(format: "%02X %02X", high, low)
                    let result = await driver.readUds(did, timeoutMs: timeoutMs)
                    if case .success(let raw) = result,
                       CanFrameParser.parseAll(raw).contains(where: { $0.bytes.contains(0x62) }) {
                        found += 1
                        transport.log(.system, "DID \(did) -> \(raw.trimmingCharacters(in: .whitespacesAndNewlines))")
                    }
                }
            }
        }
        transport.log(.system, "Skan DID \(label) zakończony, znaleziono \(found) odpowiedzi")
        return found
    }

    func scanCemDids() async {
        _ = await scanModuleDids(
            header: "726",
            label: "CEM",
            quickDids: ["40 28", "40 90", "41 7E", "EE 0B"],
            ranges: [0x5F...0x5F]
        )
    }

    func scanCpmDids() async {
        let found = await scanModuleDids(
            header: "7E3",
            label: "CPM (HS-CAN)",
            quickDids: ["04 01", "04 02", "5F 32", "5F 3B", "F1 8C"],
            ranges: [0x04...0x04, 0x40...0x41, 0x5F...0x5F, 0xF0...0xF2]
        )
        if found == 0 {
            transport.log(.system, "CPM nie odpowiada na HS-CAN, próbuję MS-CAN (STP 53)...")
            _ = await scanModuleDids(
                header: "7E3",
                label: "CPM (MS-CAN)",
                bus: .msCan,
                quickDids: ["04 01", "04 02", "5F 32", "5F 3B", "F1 8C"],
                ranges: [0x04...0x04, 0x5F...0x5F]
            )
        }
    }

    // MARK: - DPF

    func readDpf() async {
        let config = settings.dpfConfig
        guard !config.sootDid.isEmpty || !config.regenDid.isEmpty else {
            dpf = DpfData(sootRaw: "Skonfiguruj DID DPF", updated: Date())
            return
        }

        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("7E0")

        var sootValue: Double?
        var sootRaw: String?
        var regenStatus: String?

        if !config.sootDid.isEmpty {
            let result = await driver.readUds(config.sootDid, timeoutMs: 1200)
            if case .success(let raw) = result {
                sootRaw = raw
                sootValue = parseDpfValue(raw, scale: config.sootScale, unit: config.sootUnit)
            }
        }
        if !config.regenDid.isEmpty {
            let result = await driver.readUds(config.regenDid, timeoutMs: 1200)
            if case .success(let raw) = result {
                regenStatus = raw
            }
        }

        dpf = DpfData(
            sootValue: sootValue,
            sootRaw: sootRaw,
            regenStatus: regenStatus,
            updated: Date()
        )
    }

    // MARK: - Rejestrator

    func startTrip() {
        tripBuffer.removeAll()
        isRecording = true
        isTripPaused = false
        hasTripData = false
    }

    func stopTrip() {
        isRecording = false
        isTripPaused = false
    }

    func setTripPaused(_ paused: Bool) {
        guard isRecording else { return }
        isTripPaused = paused
    }

    func exportTripCsv() -> String {
        var csv = "time,voltage,coolant,rpm,speed\n"
        let formatter = ISO8601DateFormatter()
        for sample in tripBuffer {
            let voltage = sample.voltage.map { String(format: "%.2f", $0) } ?? ""
            let coolant = sample.coolantTempC.map { String(format: "%.1f", $0) } ?? ""
            let rpm = sample.rpm.map(String.init) ?? ""
            let speed = sample.speedKmh.map(String.init) ?? ""
            csv += "\(formatter.string(from: sample.time)),\(voltage),\(coolant),\(rpm),\(speed)\n"
        }
        return csv
    }

    // MARK: - Kodowanie

    func readCoding(_ item: CodingItem) async -> String? {
        await withBus(item.bus)
        _ = await driver.setHeader(item.module)
        let result = await driver.readUds(item.did, timeoutMs: 1500)
        if case .success(let raw) = result {
            return extractDidValue(raw)
        }
        return nil
    }

    func writeCoding(_ item: CodingItem) async -> Result<String, Error> {
        guard !settings.safetySettings.readOnlyMode else {
            return .failure(DriverError.parse(readOnlyMessage))
        }
        if settings.safetySettings.validateHex {
            guard isValidHex(item.did), isValidHex(item.valueHex) else {
                return .failure(DriverError.parse("Nieprawidłowy zapis — DID lub wartość nie są bajtami HEX"))
            }
            if let original = item.originalHex,
               let originalBytes = hexBytes(original),
               let newBytes = hexBytes(item.valueHex),
               originalBytes.count != newBytes.count {
                return .failure(
                    DriverError.parse(
                        "Nowa wartość ma \(newBytes.count) bajtów, a oryginał \(originalBytes.count). Odmowa zapisu."
                    )
                )
            }
        }

        await withBus(item.bus)
        _ = await driver.setHeader(item.module)

        var original = item.originalHex
        if original == nil {
            original = await readCoding(item) ?? ""
            if let index = settings.codingItems.firstIndex(where: { $0.id == item.id }) {
                settings.codingItems[index].originalHex = original
            }
        }

        let result = await driver.sendUds("2E \(item.did) \(item.valueHex)", timeoutMs: 2000)
        guard case .success(let raw) = result else {
            return result
        }

        var response = raw
        if let readBack = await readCoding(item) {
            if readBack.uppercased() != item.valueHex.uppercased() {
                response += " — UWAGA: odczyt zwrotny \(readBack) różni się od zapisanej wartości"
            } else {
                response += " — zweryfikowano odczytem zwrotnym"
            }
        }
        return .success(response)
    }

    func restoreCoding(_ item: CodingItem) async -> Result<String, Error> {
        guard !settings.safetySettings.readOnlyMode else {
            return .failure(DriverError.parse(readOnlyMessage))
        }
        guard let original = item.originalHex else {
            return .failure(DriverError.parse("Brak kopii oryginalnej wartości"))
        }
        if settings.safetySettings.validateHex, !isValidHex(original) {
            return .failure(DriverError.parse("Kopia oryginalnej wartości jest nieprawidłowa"))
        }
        var backup = item
        backup.valueHex = original
        return await writeCoding(backup)
    }

    // MARK: - Serwis

    func resetServiceInterval() async {
        guard writeAllowed(message: &lastDiagnosticMessage) else { return }
        let command = settings.sriCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else {
            lastDiagnosticMessage = "Skonfiguruj komendę SRI w ustawieniach"
            return
        }
        _ = await driver.switchToHsCan()
        activeBus = .hsCan
        _ = await driver.setHeader("726")
        let result = await driver.sendUds(command, timeoutMs: 2500)
        switch result {
        case .success:
            lastDiagnosticMessage = "Wysłano reset interwału serwisowego"
        case .failure(let error):
            lastDiagnosticMessage = error.localizedDescription
        }
    }

    // MARK: - Alerty

    private func evaluateAlerts(_ telemetry: TelemetryData) {
        let settings = settings.alertSettings

        if settings.lowVoltageEnabled,
           let voltage = telemetry.voltage,
           voltage < settings.lowVoltageThreshold,
           Date().timeIntervalSince(lastLowVoltageAlert) > 300 {
            lastLowVoltageAlert = Date()
            let message = String(format: "Niskie napięcie akumulatora: %.1f V", voltage)
            alertEvents.insert(AlertEvent(kind: .lowVoltage, message: message), at: 0)
            NotificationManager.post(title: "Volvo P3", body: message)
        }

        if settings.highCoolantEnabled,
           let coolant = telemetry.coolantTempC,
           coolant > settings.highCoolantThreshold,
           Date().timeIntervalSince(lastHighCoolantAlert) > 300 {
            lastHighCoolantAlert = Date()
            let message = String(format: "Wysoka temperatura płynu: %.0f °C", coolant)
            alertEvents.insert(AlertEvent(kind: .highCoolant, message: message), at: 0)
            NotificationManager.post(title: "Volvo P3", body: message)
        }
    }

    private var knownDtcCodes = Set<String>()

    private func checkNewDtc(_ entries: [DtcEntry]) {
        guard settings.alertSettings.newDtcEnabled else { return }
        for entry in entries where !knownDtcCodes.contains(entry.code) {
            alertEvents.insert(
                AlertEvent(kind: .newDtc, message: "Nowy błąd \(entry.code): \(entry.description)"),
                at: 0
            )
            NotificationManager.post(title: "Volvo P3", body: "Nowy błąd \(entry.code)")
        }
        knownDtcCodes.formUnion(entries.map(\.code))
    }

    // MARK: - Parsery

    private func parseObdDtc(_ raw: String, pending: Bool, module: String) -> [DtcEntry] {
        let service: UInt8 = pending ? 0x47 : 0x43
        var entries: [DtcEntry] = []
        for frame in CanFrameParser.parseAll(raw) {
            guard let index = frame.bytes.firstIndex(of: service) else { continue }
            var cursor = index + 1
            while cursor + 1 < frame.bytes.count {
                let code = decodeDtc(frame.bytes[cursor], frame.bytes[cursor + 1])
                entries.append(
                    DtcEntry(
                        code: code,
                        description: describeDtc(code),
                        module: module,
                        status: pending ? "pending" : "potwierdzony",
                        pending: pending
                    )
                )
                cursor += 2
            }
        }
        return dedupe(entries)
    }

    private func parseUdsDtc(_ raw: String, module: String) -> [DtcEntry] {
        var entries: [DtcEntry] = []
        for frame in CanFrameParser.parseAll(raw) {
            guard let index = frame.bytes.firstIndex(of: 0x59) else { continue }
            var cursor = index + 2
            while cursor + 2 < frame.bytes.count {
                let code = decodeDtc(frame.bytes[cursor], frame.bytes[cursor + 1])
                let status = frame.bytes[cursor + 2]
                entries.append(
                    DtcEntry(
                        code: code,
                        description: describeDtc(code),
                        module: module,
                        status: dtcStatusDescription(status),
                        pending: false
                    )
                )
                cursor += 4
            }
        }
        return dedupe(entries)
    }

    private func decodeDtc(_ a: UInt8, _ b: UInt8) -> String {
        let letters = ["P", "C", "B", "U"]
        let type = Int((a >> 6) & 0x03)
        let first = Int((a >> 4) & 0x03)
        let second = Int(a & 0x0F)
        let third = Int((b >> 4) & 0x0F)
        let fourth = Int(b & 0x0F)
        let hex = Array("0123456789ABCDEF")
        return "\(letters[type])\(first)\(hex[second])\(hex[third])\(hex[fourth])"
    }

    private func dedupe(_ entries: [DtcEntry]) -> [DtcEntry] {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.code).inserted }
    }

    private func dedupeAcrossModules(_ entries: [DtcEntry]) -> [DtcEntry] {
        var seen = Set<String>()
        return entries.filter { seen.insert("\($0.module)|\($0.code)").inserted }
    }

    private func dtcStatusDescription(_ status: UInt8) -> String {
        if status & 0x08 != 0 { return "potwierdzony" }
        if status & 0x02 != 0 { return "oczekujący" }
        return String(format: "0x%02X", status)
    }

    private func describeDtc(_ code: String) -> String {
        let common: [String: String] = [
            "P0234": "Nadmierne doładowanie turbosprężarki",
            "P0299": "Zbyt niskie ciśnienie doładowania",
            "P0401": "Niewystarczający przepływ EGR",
            "P0420": "Skuteczność katalizatora poniżej progu",
            "P0087": "Zbyt niskie ciśnienie paliwa",
            "P0128": "Termostat — temperatura poniżej progu",
            "P0115": "Obwód czujnika temperatury płynu",
            "P0335": "Obwód czujnika położenia wału",
            "P2458": "Czas trwania regeneracji DPF"
        ]
        if let known = common[code] { return known }
        return "Kod diagnostyczny \(code)"
    }

    private func extractDidValue(_ raw: String) -> String? {
        guard let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62) else {
            return nil
        }
        return Array(frame.bytes.dropFirst(index + 3))
            .map { String(format: "%02X", $0) }
            .joined(separator: " ")
    }

    private func parseDpfValue(_ raw: String, scale: Double, unit: String) -> Double? {
        guard let frame = CanFrameParser.parseAll(raw).first(where: { $0.bytes.contains(0x62) }),
              let index = frame.bytes.firstIndex(of: 0x62),
              let value = frame.bytes.dropFirst(index + 3).first else {
            return nil
        }
        let scaled = Double(value) * scale
        return unit == "%" ? min(100, max(0, scaled)) : scaled
    }

    private func withBus(_ bus: ActiveBusKind) async {
        switch bus {
        case .msCan:
            _ = await driver.switchToMsCan()
            activeBus = .msCan
        case .hsCan:
            _ = await driver.switchToHsCan()
            activeBus = .hsCan
        }
    }

    // MARK: - Bezpieczeństwo zapisu

    private var readOnlyMessage: String {
        "Zapis zablokowany. Wyłącz tryb tylko do odczytu w zakładce Serwis."
    }

    private func writeAllowed(message: inout String) -> Bool {
        if settings.safetySettings.readOnlyMode {
            message = readOnlyMessage
            return false
        }
        return true
    }

    private func isValidHex(_ value: String) -> Bool {
        let bytes = value.split(separator: " ")
        return !bytes.isEmpty && bytes.allSatisfy { token in
            token.count == 2 && token.allSatisfy(\.isHexDigit)
        }
    }

    private func hexBytes(_ value: String) -> [UInt8]? {
        let tokens = value.split(separator: " ")
        guard tokens.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isHexDigit) }) else {
            return nil
        }
        return tokens.compactMap { UInt8($0, radix: 16) }
    }

    static func decodeUds(_ response: String, expectedHeader: String = "72E") -> UdsResult {
        let frames = CanFrameParser.parseAll(response)

        if let negative = frames.first(where: { $0.bytes.contains(0x7F) }),
           let index = negative.bytes.firstIndex(of: 0x7F) {
            let service = negative.bytes.count > index + 1 ? String(format: "%02X", negative.bytes[index + 1]) : nil
            let nrc = negative.bytes.count > index + 2 ? negative.bytes[index + 2] : nil
            return UdsResult(
                positive: false,
                service: service,
                nrcCode: nrc,
                nrcDescription: nrc.map(decodeNrc),
                raw: response
            )
        }

        if let positive = frames.first(where: {
            $0.header.uppercased() == expectedHeader.uppercased() &&
            $0.bytes.contains(where: { [UInt8(0x6F), 0x71, 0x6E, 0x62].contains($0) })
        }) {
            let sid = positive.bytes.first(where: { [UInt8(0x6F), 0x71, 0x6E, 0x62].contains($0) }) ?? 0xFF
            return UdsResult(
                positive: true,
                service: String(format: "%02X", sid),
                nrcCode: nil,
                nrcDescription: nil,
                raw: response
            )
        }

        return UdsResult(positive: false, service: nil, nrcCode: nil, nrcDescription: nil, raw: response)
    }

    static func decodeNrc(_ code: UInt8) -> String {
        switch code {
        case 0x10: return "generalReject"
        case 0x11: return "serviceNotSupported"
        case 0x12: return "subFunctionNotSupported"
        case 0x13: return "incorrectMessageLengthOrInvalidFormat"
        case 0x22: return "conditionsNotCorrect (np. za mało paliwa / niskie napięcie)"
        case 0x24: return "requestSequenceError"
        case 0x31: return "requestOutOfRange"
        case 0x33: return "securityAccessDenied"
        case 0x35: return "invalidKey"
        case 0x72: return "generalProgrammingFailure"
        case 0x78: return "requestCorrectlyReceivedResponsePending"
        default: return "unknownNrc"
        }
    }
}
