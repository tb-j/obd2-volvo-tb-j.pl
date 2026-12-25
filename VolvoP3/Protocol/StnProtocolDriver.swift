import Foundation
import CoreBluetooth

enum DriverError: LocalizedError {
    case parse(String)

    var errorDescription: String? {
        switch self {
        case .parse(let message): return message
        }
    }
}

@MainActor
final class StnProtocolDriver {
    let transport: BluetoothTransport

    init(transport: BluetoothTransport) {
        self.transport = transport
    }

    var connectionState: ConnectionState { transport.connectionState }

    func connect(_ peripheral: CBPeripheral) {
        transport.connect(peripheral)
    }

    func disconnect() {
        transport.disconnect()
    }

    func initAdapter() async -> Result<Void, Error> {
        let sequence: [(String, UInt64)] = [
            ("ATZ", 2500),
            ("ATE0", 800),
            ("ATL0", 800),
            ("ATS0", 800),
            ("ATH1", 800),
            ("ATCAF1", 800)
        ]
        for (command, timeout) in sequence {
            let result = await transport.send(at: command, timeoutMs: timeout)
            if case .failure(let error) = result {
                return .failure(error)
            }
        }
        return .success(())
    }

    func switchToMsCan() async -> Result<Void, Error> {
        // STP 51 to surowy ISO 11898 CAN 11-bit @ 125 kbps — dobre do monitorowania
        // (ATMA), ale NIE do zapytań UDS (22/2E/2F), bo adapter nie dodaje wtedy
        // nagłówka ISO-TP (PCI). Zapytania diagnostyczne na MS-CAN wymagają
        // protokołu ISO 15765 11-bit @ 125 kbps, czyli STP 53.
        // vLinker MC+ po STP 53 potrafi zresetować ATE0/ATS0/ATH1, więc
        // ustawienia formatowania są tu aplikowane ponownie.
        if case .failure(let error) = await transport.send(at: "STP 53") {
            return .failure(error)
        }
        return await applyFormatting()
    }

    func applyFormatting() async -> Result<Void, Error> {
        let sequence = ["ATE0", "ATL0", "ATS0", "ATH1", "ATCAF1"]
        for command in sequence {
            let result = await transport.send(at: command)
            if case .failure(let error) = result {
                return .failure(error)
            }
        }
        return .success(())
    }

    func switchToHsCan() async -> Result<Void, Error> {
        asVoid(await transport.send(at: "STP 33"))
    }

    func setHeader(_ address: String) async -> Result<Void, Error> {
        asVoid(await transport.send(at: "ATSH \(address)"))
    }

    func setCanAutoFormatting(_ enabled: Bool) async -> Result<Void, Error> {
        asVoid(await transport.send(at: enabled ? "ATCAF1" : "ATCAF0"))
    }

    func setHeadersOn(_ enabled: Bool) async -> Result<Void, Error> {
        asVoid(await transport.send(at: enabled ? "ATH1" : "ATH0"))
    }

    func send(at command: String, timeoutMs: UInt64 = 1500) async -> Result<String, Error> {
        await transport.send(at: command, timeoutMs: timeoutMs)
    }

    func sendUds(_ payload: String, timeoutMs: UInt64 = 1500) async -> Result<String, Error> {
        await transport.send(at: payload, timeoutMs: timeoutMs)
    }

    func readUds(_ did: String, timeoutMs: UInt64 = 1500) async -> Result<String, Error> {
        await transport.send(at: "22 \(did)", timeoutMs: timeoutMs)
    }

    func readVoltage() async -> Result<Double, Error> {
        let result = await transport.send(at: "ATRV", timeoutMs: 1500)
        switch result {
        case .success(let text):
            let pattern = #"(\d+(?:[.,]\d+)?)\s*V"#
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                return .failure(DriverError.parse("Błąd wyrażenia napięcia"))
            }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            guard let match = regex.firstMatch(in: text, range: range),
                  let captureRange = Range(match.range(at: 1), in: text) else {
                return .failure(DriverError.parse("Nie rozpoznano napięcia"))
            }
            let raw = text[captureRange].replacingOccurrences(of: ",", with: ".")
            guard let value = Double(raw) else {
                return .failure(DriverError.parse("Nieprawidłowa wartość napięcia"))
            }
            return .success(value)
        case .failure(let error):
            return .failure(error)
        }
    }

    func wakeUpBus(frames: [String], repeat count: Int, delayMs: UInt64) async -> Result<Void, Error> {
        let safeFrames = frames.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !safeFrames.isEmpty else { return .success(()) }

        for _ in 0..<max(1, count) {
            for frame in safeFrames {
                let result = await transport.send(at: frame, timeoutMs: 1500)
                if case .failure(let error) = result {
                    return .failure(error)
                }
                try? await Task.sleep(nanoseconds: delayMs * 1_000_000)
            }
        }
        return .success(())
    }

    func startMonitor() -> Bool {
        transport.startMonitor()
    }

    func stopMonitor() {
        transport.stopMonitor()
    }

    func isMonitoring() -> Bool {
        transport.isMonitoring
    }

    private func asVoid(_ result: Result<String, Error>) -> Result<Void, Error> {
        switch result {
        case .success: return .success(())
        case .failure(let error): return .failure(error)
        }
    }
}
