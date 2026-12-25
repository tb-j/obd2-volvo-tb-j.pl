import Foundation

enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
}

enum ActiveBus: Equatable {
    case none
    case msCan
    case hsCan
}

enum WebastoStatus {
    case unknown
    case off
    case starting
    case running
    case coolingDown
    case error
}

struct TelemetryData {
    var voltage: Double?
    var coolantTempC: Double?
    var outsideTempC: Double?
    var intakeTempC: Double?
    var rpm: Int?
    var speedKmh: Int?
    var fuelLevelPct: Double?
    var engineLoadPct: Double?
    var batterySocPct: Double?
    var batteryCurrentA: Double?
    var oilTempC: Double?
    var mapKpa: Double?
    var mafGs: Double?
    var throttlePct: Double?
    var baroKpa: Double?
    var fuelPressureKpa: Double?
    var fuelRailPressureKpa: Double?
    var egrPct: Double?
    var egt1C: Double?
    var egt2C: Double?
    var acceleratorPedalPct: Double?
    var torquePct: Double?
    var engineFuelRateLph: Double?
    var timingAdvanceDeg: Double?
    var runtimeSec: Int?
    var distanceMilKm: Int?
    var controlModuleVoltage: Double?
    var shortFuelTrimPct: Double?
    var longFuelTrimPct: Double?
    var sootValue: Double?
    var regenDistanceKm: Int?
    var frpRequestedKpa: Double?
    var mapRequestedKpa: Double?
    var egrActualPct: Double?
    var injectorCorrections: [Double] = []
    var webastoStatus: WebastoStatus = .unknown
    var lastUpdated = Date()
}

enum LiveMetric: String, CaseIterable, Identifiable {
    case coolantTemp
    case rpm
    case speed
    case intakeTemp
    case outsideTemp
    case oilTemp
    case map
    case maf
    case throttle
    case engineLoad
    case fuelLevel
    case batteryVoltage
    case batteryCurrent
    case baro
    case fuelPressure
    case fuelRailPressure
    case egr
    case egt1
    case egt2
    case accelerator
    case torque
    case fuelRate
    case timingAdvance
    case controlVoltage
    case shortFuelTrim
    case longFuelTrim

    var id: String { rawValue }

    var title: String {
        switch self {
        case .coolantTemp: return "Temperatura płynu"
        case .rpm: return "Obroty silnika"
        case .speed: return "Prędkość"
        case .intakeTemp: return "Temperatura dolotowa"
        case .outsideTemp: return "Temperatura zewnętrzna"
        case .oilTemp: return "Temperatura oleju"
        case .map: return "Ciśnienie w kolektorze"
        case .maf: return "Przepływ powietrza"
        case .throttle: return "Przepustnica"
        case .engineLoad: return "Obciążenie silnika"
        case .fuelLevel: return "Poziom paliwa"
        case .batteryVoltage: return "Napięcie akumulatora"
        case .batteryCurrent: return "Prąd akumulatora"
        case .baro: return "Ciśnienie atmosferyczne"
        case .fuelPressure: return "Ciśnienie paliwa"
        case .fuelRailPressure: return "Ciśnienie paliwa (rail)"
        case .egr: return "EGR"
        case .egt1: return "Temperatura spalin 1"
        case .egt2: return "Temperatura spalin 2"
        case .accelerator: return "Pedal gazu"
        case .torque: return "Moment obrotowy"
        case .fuelRate: return "Zużycie paliwa"
        case .timingAdvance: return "Kąt wyprzedzenia"
        case .controlVoltage: return "Napięcie sterownika"
        case .shortFuelTrim: return "Korekta paliwa (krótka)"
        case .longFuelTrim: return "Korekta paliwa (długa)"
        }
    }

    var unit: String {
        switch self {
        case .rpm: return "RPM"
        case .speed: return "km/h"
        case .map, .baro, .fuelPressure, .fuelRailPressure: return "kPa"
        case .maf: return "g/s"
        case .throttle, .engineLoad, .fuelLevel, .egr, .accelerator, .torque,
             .shortFuelTrim, .longFuelTrim:
            return "%"
        case .batteryVoltage, .controlVoltage: return "V"
        case .batteryCurrent: return "A"
        case .fuelRate: return "L/h"
        case .timingAdvance: return "°"
        default: return "°C"
        }
    }
}

struct UdsResult {
    let positive: Bool
    let service: String?
    let nrcCode: UInt8?
    let nrcDescription: String?
    let raw: String

    var message: String {
        if positive {
            return "Potwierdzenie UDS: \(service ?? "")"
        }
        if let nrcCode {
            return String(format: "Błąd UDS 0x%02X – %@", nrcCode, nrcDescription ?? "nieznany kod")
        }
        return "Brak jednoznacznej odpowiedzi UDS"
    }
}

enum ConsoleDirection {
    case tx
    case rx
    case system
}

struct ConsoleEntry: Identifiable {
    let id = UUID()
    let direction: ConsoleDirection
    let text: String
    let date = Date()
}

extension ConsoleEntry {
    static let logDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    var logLine: String {
        let prefix: String
        switch direction {
        case .tx: prefix = "TX"
        case .rx: prefix = "RX"
        case .system: prefix = "SYS"
        }
        return "[\(Self.logDateFormatter.string(from: date))] \(prefix)  \(text)"
    }
}

struct DtcEntry: Identifiable, Equatable {
    let id = UUID()
    let code: String
    let description: String
    let module: String
    let status: String
    let pending: Bool
    let timestamp = Date()
}

struct AlertEvent: Identifiable, Equatable {
    let id = UUID()
    let kind: AlertKind
    let message: String
    let date = Date()
}

enum AlertKind: String, Codable, CaseIterable {
    case lowVoltage
    case highCoolant
    case newDtc
}

struct AlertSettings: Codable, Equatable {
    var lowVoltageEnabled = true
    var lowVoltageThreshold = 11.8
    var highCoolantEnabled = true
    var highCoolantThreshold = 105.0
    var newDtcEnabled = true
}

struct SafetySettings: Codable, Equatable {
    var readOnlyMode = true
    var confirmWrites = true
    var validateHex = true
}

struct CodingItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var module: String
    var bus: ActiveBusKind
    var did: String
    var valueHex: String
    var originalHex: String?
}

enum ActiveBusKind: String, Codable, CaseIterable {
    case msCan
    case hsCan

    var activeBus: ActiveBus {
        switch self {
        case .msCan: return .msCan
        case .hsCan: return .hsCan
        }
    }
}

struct DiagnosticModule: Identifiable {
    let header: String
    let name: String
    let clearable: Bool

    var id: String { header }
}

extension DiagnosticModule {
    static let supported: [DiagnosticModule] = [
        DiagnosticModule(header: "7E0", name: "ECM (silnik)", clearable: true),
        DiagnosticModule(header: "7E1", name: "TCM (skrzynia)", clearable: true),
        DiagnosticModule(header: "726", name: "CEM (centralny)", clearable: true),
        DiagnosticModule(header: "760", name: "BCM (hamulce)", clearable: true),
        DiagnosticModule(header: "737", name: "SRS (poduszki)", clearable: false),
        DiagnosticModule(header: "730", name: "PSCM (wspomaganie)", clearable: true),
        DiagnosticModule(header: "756", name: "PBM (hamulec postojowy)", clearable: true),
        DiagnosticModule(header: "720", name: "DIM (zegary)", clearable: true),
        DiagnosticModule(header: "797", name: "SAS (kąt skrętu)", clearable: true),
        DiagnosticModule(header: "736", name: "PAM (parkowanie)", clearable: true),
        DiagnosticModule(header: "733", name: "CCM (klimatyzacja)", clearable: true),
        DiagnosticModule(header: "7E3", name: "CPM (ogrzewanie)", clearable: true),
        DiagnosticModule(header: "740", name: "DDM (drzwi kierowcy)", clearable: true),
        DiagnosticModule(header: "741", name: "PDM (drzwi pasażera)", clearable: true),
        DiagnosticModule(header: "744", name: "PSM (fotele)", clearable: true),
        DiagnosticModule(header: "791", name: "TRM (przyczepa)", clearable: true),
        DiagnosticModule(header: "754", name: "PHM (telefon)", clearable: true),
        DiagnosticModule(header: "7E7", name: "RDCM (AWD)", clearable: true),
        DiagnosticModule(header: "7C7", name: "ACCM (tempomat)", clearable: true),
        DiagnosticModule(header: "731", name: "KVM (keyless)", clearable: true),
        DiagnosticModule(header: "7A4", name: "AUD (audio)", clearable: true)
    ]
}

struct DpfConfig: Codable, Equatable {
    var sootDid = ""
    var sootLabel = "Sadza DPF"
    var sootScale = 1.0
    var sootUnit = "%"
    var regenDid = ""
    var regenLabel = "Regeneracja DPF"
}

struct LiveDashboardConfig: Codable, Equatable {
    var egt1Did = ""
    var egt2Did = ""
    var egtScale = 1.0
    var regenDistanceDid = ""
    var regenDistanceScale = 1.0
    var frpRequestedDid = ""
    var frpRequestedScale = 1.0
    var mapRequestedDid = ""
    var mapRequestedScale = 1.0
    var egrActualDid = ""
    var egrActualScale = 1.0
    var injectorDid1 = ""
    var injectorDid2 = ""
    var injectorDid3 = ""
    var injectorDid4 = ""
    var injectorScale = 1.0
}

struct DpfData {
    var sootValue: Double?
    var sootRaw: String?
    var regenStatus: String?
    var updated = Date()
}

struct TripSample: Codable {
    let time: Date
    let voltage: Double?
    let coolantTempC: Double?
    let rpm: Int?
    let speedKmh: Int?
}

struct VehicleProfile: Codable, Equatable {
    var model = "V70 P3"
    var year = 2016
    var engine = "2.0 D3"
    var note = "polift"
}
