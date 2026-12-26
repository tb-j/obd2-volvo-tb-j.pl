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
        case .coolantTemp: return L10n.t("Temperatura płynu")
        case .rpm: return L10n.t("Obroty silnika")
        case .speed: return L10n.t("Prędkość")
        case .intakeTemp: return L10n.t("Temperatura dolotowa")
        case .outsideTemp: return L10n.t("Temperatura zewnętrzna")
        case .oilTemp: return L10n.t("Temperatura oleju")
        case .map: return L10n.t("Ciśnienie w kolektorze")
        case .maf: return L10n.t("Przepływ powietrza")
        case .throttle: return L10n.t("Przepustnica")
        case .engineLoad: return L10n.t("Obciążenie silnika")
        case .fuelLevel: return L10n.t("Poziom paliwa")
        case .batteryVoltage: return L10n.t("Napięcie akumulatora")
        case .batteryCurrent: return L10n.t("Prąd akumulatora")
        case .baro: return L10n.t("Ciśnienie atmosferyczne")
        case .fuelPressure: return L10n.t("Ciśnienie paliwa")
        case .fuelRailPressure: return L10n.t("Ciśnienie paliwa (rail)")
        case .egr: return L10n.t("EGR")
        case .egt1: return L10n.t("Temperatura spalin 1")
        case .egt2: return L10n.t("Temperatura spalin 2")
        case .accelerator: return L10n.t("Pedal gazu")
        case .torque: return L10n.t("Moment obrotowy")
        case .fuelRate: return L10n.t("Zużycie paliwa")
        case .timingAdvance: return L10n.t("Kąt wyprzedzenia")
        case .controlVoltage: return L10n.t("Napięcie sterownika")
        case .shortFuelTrim: return L10n.t("Korekta paliwa (krótka)")
        case .longFuelTrim: return L10n.t("Korekta paliwa (długa)")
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
            return L10n.f("Potwierdzenie UDS: %@", service ?? "")
        }
        if let nrcCode {
            return L10n.f("Błąd UDS 0x%02X – %@", Int(nrcCode), nrcDescription ?? L10n.t("nieznany kod"))
        }
        return L10n.t("Brak jednoznacznej odpowiedzi UDS")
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
    static var supported: [DiagnosticModule] {
        [
        DiagnosticModule(header: "7E0", name: L10n.t("ECM (silnik)"), clearable: true),
        DiagnosticModule(header: "7E1", name: L10n.t("TCM (skrzynia)"), clearable: true),
        DiagnosticModule(header: "726", name: L10n.t("CEM (centralny)"), clearable: true),
        DiagnosticModule(header: "760", name: L10n.t("BCM (hamulce)"), clearable: true),
        DiagnosticModule(header: "737", name: L10n.t("SRS (poduszki)"), clearable: false),
        DiagnosticModule(header: "730", name: L10n.t("PSCM (wspomaganie)"), clearable: true),
        DiagnosticModule(header: "756", name: L10n.t("PBM (hamulec postojowy)"), clearable: true),
        DiagnosticModule(header: "720", name: L10n.t("DIM (zegary)"), clearable: true),
        DiagnosticModule(header: "797", name: L10n.t("SAS (kąt skrętu)"), clearable: true),
        DiagnosticModule(header: "736", name: L10n.t("PAM (parkowanie)"), clearable: true),
        DiagnosticModule(header: "733", name: L10n.t("CCM (klimatyzacja)"), clearable: true),
        DiagnosticModule(header: "7E3", name: L10n.t("CPM (ogrzewanie)"), clearable: true),
        DiagnosticModule(header: "740", name: L10n.t("DDM (drzwi kierowcy)"), clearable: true),
        DiagnosticModule(header: "741", name: L10n.t("PDM (drzwi pasażera)"), clearable: true),
        DiagnosticModule(header: "744", name: L10n.t("PSM (fotele)"), clearable: true),
        DiagnosticModule(header: "791", name: L10n.t("TRM (przyczepa)"), clearable: true),
        DiagnosticModule(header: "754", name: L10n.t("PHM (telefon)"), clearable: true),
        DiagnosticModule(header: "7E7", name: L10n.t("RDCM (AWD)"), clearable: true),
        DiagnosticModule(header: "7C7", name: L10n.t("ACCM (tempomat)"), clearable: true),
        DiagnosticModule(header: "731", name: L10n.t("KVM (keyless)"), clearable: true),
        DiagnosticModule(header: "7A4", name: L10n.t("AUD (audio)"), clearable: true)
        ]
    }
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

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case polish = "pl"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .polish: return "Polski"
        case .english: return "English"
        }
    }
}

enum L10n {
    static var language: AppLanguage = .polish

    static func t(_ key: String) -> String {
        guard language == .english, let translated = english[key] else { return key }
        return translated
    }

    static func f(_ key: String, _ arguments: CVarArg...) -> String {
        let template = t(key)
        return String(format: template, arguments: arguments)
    }

    private static let english: [String: String] = [
        "Panel": "Dashboard",
        "Sniffer": "Sniffer",
        "Diagnostyka": "Diagnostics",
        "Kodowanie": "Coding",
        "Serwis": "Service",
        "Ustawienia": "Settings",

        "Połączenie z adapterem": "Adapter connection",
        "Rozłączony": "Disconnected",
        "Łączenie...": "Connecting...",
        "Połączono": "Connected",
        "Połączono z %@": "Connected to %@",
        "Parametry na żywo": "Live parameters",
        "Napięcie akumulatora": "Battery voltage",
        "SOC akumulatora": "Battery SOC",
        "Prąd akumulatora": "Battery current",
        "Temperatura płynu": "Coolant temperature",
        "Temperatura oleju": "Oil temperature",
        "Temperatura dolotowa": "Intake air temperature",
        "Temperatura zewnętrzna": "Outside temperature",
        "Obroty silnika": "Engine speed",
        "Obciążenie silnika": "Engine load",
        "Ciśnienie w kolektorze": "Manifold pressure",
        "Przepływ powietrza (MAF)": "Air flow (MAF)",
        "Przepustnica": "Throttle",
        "Pedal gazu": "Accelerator pedal",
        "Moment obrotowy": "Engine torque",
        "Ciśnienie atmosferyczne": "Atmospheric pressure",
        "Ciśnienie paliwa": "Fuel pressure",
        "Ciśnienie paliwa (rail)": "Fuel rail pressure",
        "EGR": "EGR",
        "Temperatura spalin 1": "Exhaust gas temperature 1",
        "Temperatura spalin 2": "Exhaust gas temperature 2",
        "Zużycie paliwa": "Fuel consumption",
        "Kąt wyprzedzenia": "Timing advance",
        "Napięcie sterownika": "Module voltage",
        "Czas pracy silnika": "Engine run time",
        "Dystans z MIL": "Distance with MIL",
        "Korekta paliwa (krótka)": "Fuel trim (short)",
        "Korekta paliwa (długa)": "Fuel trim (long)",
        "Poziom paliwa": "Fuel level",
        "Status pieca": "Parking heater status",
        "Jazda i DPF": "Driving and DPF",
        "EGT przed DPF": "EGT before DPF",
        "EGT za DPF": "EGT after DPF",
        "Sadza DPF": "DPF soot",
        "Od regeneracji": "Since regeneration",
        "Płyn chłodzący": "Coolant",
        "Olej silnikowy": "Engine oil",
        "Trwa wypalanie DPF — nie gaś silnika.": "DPF regeneration in progress — keep the engine running.",
        "Układ wtryskowy i paliwowy": "Injection and fuel system",
        "Zadane:": "Requested:",
        "Rzeczywiste:": "Actual:",
        "Wtryskiwacz cyl. %d": "Injector cyl. %d",
        "Korekty bliskie 0 są prawidłowe; odchyłki powyżej ±1,5 mg/skok wymagają uwagi.": "Trims close to 0 are normal; deviations above ±1.5 mg/stroke need attention.",
        "Doładowanie i powietrze": "Boost and air",
        "Doładowanie (MAP)": "Boost (MAP)",
        "Zasilanie i ładowanie": "Power and charging",
        "Napięcie spoczynkowe niskie — sprawdź akumulator główny lub pomocniczy.": "Resting voltage is low — check the main or auxiliary battery.",
        "nieznany": "unknown",
        "wyłączony": "off",
        "rozruch": "starting",
        "praca pełna": "running",
        "wychładzanie": "cooling down",
        "błąd": "error",

        "Live Data": "Live Data",
        "Rejestrator jazdy": "Trip recorder",
        "Eksport CSV": "Export CSV",
        "Zapisuje napięcie, temperaturę płynu, obroty i prędkość co 1 s.": "Records voltage, coolant temperature, RPM and speed every 1 s.",
        "Wykresy na żywo": "Live charts",
        "Wybierz": "Select",
        "Zaznacz przynajmniej jeden parametr, aby zobaczyć wykresy.": "Select at least one parameter to see charts.",
        "Czekam na dane...": "Waiting for data...",
        "Czas": "Time",
        "Wartość": "Value",
        "rozłączony": "disconnected",
        "łączenie": "connecting",
        "połączono": "connected",
        "brak szyny": "no bus",
        "MS-CAN": "MS-CAN",
        "HS-CAN": "HS-CAN",
        "Zaznacz parametry, które mają być widoczne jednocześnie": "Select parameters to show at the same time",
        "Wybór wykresów": "Chart selection",
        "Gotowe": "Done",

        "Sniffer / UDS": "Sniffer / UDS",
        "Terminal CAN": "CAN terminal",
        "Zatrzymaj nasłuch": "Stop monitoring",
        "Start ATMA (MS-CAN)": "Start ATMA (MS-CAN)",
        "Wyślij": "Send",
        "Skanowanie DID CEM...": "Scanning CEM DIDs...",
        "Skanuj DID CEM (HS-CAN)": "Scan CEM DIDs (HS-CAN)",
        "Czytaj DID CEM (HS-CAN)": "Read CEM DID (HS-CAN)",
        "Skanowanie DID CPM...": "Scanning CPM DIDs...",
        "Skanuj DID CPM (7E3, HS→MS)": "Scan CPM DIDs (7E3, HS→MS)",
        "Czytaj DID CPM (7E3, HS→MS)": "Read CPM DID (7E3, HS→MS)",
        "Skanowanie DID ECM...": "Scanning ECM DIDs...",
        "Skanuj DID ECM (7E0, HS-CAN)": "Scan ECM DIDs (7E0, HS-CAN)",
        "Czytaj DID ECM (7E0, HS-CAN)": "Read ECM DID (7E0, HS-CAN)",
        "Komenda AT / ramka / DID (np. 5F 32)": "AT command / frame / DID (e.g. 5F 32)",
        "Konsola": "Console",
        "Skopiowano": "Copied",
        "Kopiuj": "Copy",
        "Brak zdarzeń. Włącz nasłuch lub wyślij komendę.": "No events. Start monitoring or send a command.",
        "Konfiguracja UDS / DID": "UDS / DID configuration",
        "Nagłówek CPM (ATSH)": "CPM header (ATSH)",
        "DID statusu pieca": "Parking heater status DID",
        "DID SOC akumulatora (opcjonalnie)": "Battery SOC DID (optional)",
        "Zapisz konfigurację": "Save configuration",

        "Potwierdź kasowanie": "Confirm clearing",
        "Kasowanie resetuje gotowość OBD i nie naprawia przyczyny usterki.": "Clearing resets OBD readiness and does not fix the cause of the fault.",
        "Kasuj": "Clear",
        "Skanuję moduły…": "Scanning modules...",
        "Pełna diagnostyka błędów": "Full fault diagnostics",
        "Błędy silnika (OBD2)": "Engine faults (OBD2)",
        "Kasowanie zablokowane — tryb tylko do odczytu.": "Clearing blocked — read-only mode.",
        "Bieżące": "Current",
        "Pending": "Pending",
        "Moduły (UDS 0x19)": "Modules (UDS 0x19)",
        "Kasuj ECM": "Clear ECM",
        "Kasuj CEM": "Clear CEM",
        "Pomiary": "Measurements",
        "DID-y wskaźników DPF, wtrysku i doładowania": "DPF, injection and boost indicator DIDs",
        "Wynik": "Result",
        "Brak odczytanych błędów": "No faults read",
        "OBD2 %@": "OBD2 %@",
        "Freeze frame": "Freeze frame",
        "Brak danych freeze frame": "No freeze frame data",
        "Odczytaj freeze frame": "Read freeze frame",

        "Profil pojazdu": "Vehicle profile",
        "Model": "Model",
        "Rocznik": "Year",
        "Silnik": "Engine",
        "Zapisz profil": "Save profile",
        "polift": "facelift",
        "Bezpieczeństwo": "Safety",
        "Tryb tylko do odczytu (blokuje zapisy i kasowanie)": "Read-only mode (blocks writes and clearing)",
        "Potwierdzaj zapisy": "Confirm writes",
        "Waliduj bajty HEX przed zapisem": "Validate HEX bytes before writing",
        "Zapisz ustawienia bezpieczeństwa": "Save safety settings",
        "Zapisy do auta są zablokowane. To najbezpieczniejszy stan.": "Writes to the car are blocked. This is the safest state.",
        "Zapisy odblokowane. Każdy zapis wykonuj świadomie.": "Writes enabled. Perform every write deliberately.",
        "DPF (diesel)": "DPF (diesel)",
        "DID sadzy (np. z podsłuchu)": "Soot DID (e.g. from sniffing)",
        "Mnożnik skali sadzy": "Soot scale multiplier",
        "DID regeneracji": "Regeneration DID",
        "Zapisz DID DPF": "Save DPF DIDs",
        "Odczytaj DPF": "Read DPF",
        "Sadza: %.1f %@": "Soot: %.1f %@",
        "Surowe: %@": "Raw: %@",
        "Regeneracja: %@": "Regeneration: %@",
        "Alerty": "Alerts",
        "Niskie napięcie": "Low voltage",
        "Próg napięcia (V)": "Voltage threshold (V)",
        "Wysoka temperatura płynu": "High coolant temperature",
        "Próg temperatury (°C)": "Temperature threshold (°C)",
        "Nowy błąd DTC": "New DTC",
        "Zapisz alerty": "Save alerts",
        "Historia alertów": "Alert history",
        "Komenda SRI": "SRI command",
        "Payload UDS dla CEM (np. 31 01 ...)": "UDS payload for CEM (e.g. 31 01 ...)",
        "Zapisz komendę SRI": "Save SRI command",

        "Pomiary (DID)": "Measurements (DID)",
        "Puste pole wyłącza odczyt. Wartości oznaczone „zadane” i korekty wtryskiwaczy wymagają DID-ów producenta — znajdziesz je podsłuchem (Sniffer) dla swojego ECU. DID sadzy DPF konfiguruje się w zakładce Serwis.": "An empty field disables reading. Requested values and injector trims require manufacturer DIDs — find them by sniffing (Sniffer) for your ECU. The DPF soot DID is configured in the Service tab.",
        "DPF i temperatury": "DPF and temperatures",
        "DID EGT przed DPF": "EGT before DPF DID",
        "DID EGT za DPF": "EGT after DPF DID",
        "Mnożnik EGT": "EGT multiplier",
        "DID dystansu od regeneracji": "Distance since regeneration DID",
        "Mnożnik dystansu": "Distance multiplier",
        "Wtrysk i paliwo": "Injection and fuel",
        "DID ciśnienia zadanego (FRP)": "Requested pressure DID (FRP)",
        "Mnożnik ciśnienia": "Pressure multiplier",
        "DID korekty cyl. 1": "Cyl. 1 trim DID",
        "DID korekty cyl. 2": "Cyl. 2 trim DID",
        "DID korekty cyl. 3": "Cyl. 3 trim DID",
        "DID korekty cyl. 4": "Cyl. 4 trim DID",
        "Mnożnik korekt": "Trim multiplier",
        "DID doładowania zadanego (MAP)": "Requested boost DID (MAP)",
        "Mnożnik doładowania": "Boost multiplier",
        "DID pozycji EGR (rzeczywistej)": "Actual EGR position DID",
        "Mnożnik EGR": "EGR multiplier",
        "np. 22 F1 2A": "e.g. 22 F1 2A",

        "Potwierdź zapis": "Confirm write",
        "Zapiszesz %@ do modułu %@, DID %@. Upewnij się, że to właściwa wartość.": "You will write %@ to module %@, DID %@. Make sure this is the correct value.",
        "Zapisz": "Write",
        "Przywrócić oryginał?": "Restore original?",
        "Przywróci wartość %@ w module %@.": "Restore value %@ in module %@.",
        "Przywróć": "Restore",
        "Reset interwału serwisowego": "Reset service interval",
        "Resetuj": "Reset",
        "Anuluj": "Cancel",
        "Wyślesz skonfigurowaną komendę SRI do CEM. Wykonuj tylko przy świadomie wykonywanym serwisie.": "You will send the configured SRI command to the CEM. Do this only when performing a deliberate service.",
        "Dodaj parametr DID": "Add DID parameter",
        "Nazwa (np. DRL)": "Name (e.g. DRL)",
        "Moduł (np. 726 / 7E0)": "Module (e.g. 726 / 7E0)",
        "DID (np. 04 01)": "DID (e.g. 04 01)",
        "Wartość HEX": "HEX value",
        "Szyna": "Bus",
        "Dodaj": "Add",
        "Parametry": "Parameters",
        "Tryb tylko do odczytu — zapisy są zablokowane.": "Read-only mode — writes are blocked.",
        "Brak zapisanych parametrów": "No saved parameters",
        "Wartość: %@": "Value: %@",
        "Kopia: %@": "Backup: %@",
        "Odczyt": "Read",
        "Usuń": "Delete",
        "Interwał serwisowy (SRI)": "Service interval (SRI)",
        "Wysyła skonfigurowaną komendę UDS do CEM (0x726) po MS-CAN. Komendę ustawisz w zakładce Serwis.": "Sends the configured UDS command to the CEM (0x726) over MS-CAN. Configure the command in the Service tab.",
        "Resetuj interwał serwisowy": "Reset service interval",

        "Wygląd": "Appearance",
        "Motyw": "Theme",
        "Język": "Language",
        "Wykryte urządzenia": "Discovered devices",
        "Włącz Bluetooth, aby skanować.": "Enable Bluetooth to scan.",
        "Skanuj": "Scan",
        "Wyczyść": "Clear",
        "Nie znaleziono urządzeń — naciśnij „Skanuj”.": "No devices found — tap Scan.",
        "Urządzenie bez nazwy": "Unnamed device",
        "urządzeniem BLE": "BLE device",
        "bez nazwy": "unnamed",
        "Połącz": "Connect",
        "Dziennik połączenia": "Connection log",
        "Kopiuj logi": "Copy logs",
        "Brak zdarzeń — uruchom skanowanie lub połącz się z adapterem.": "No events — start scanning or connect to the adapter.",

        "Systemowy": "System",
        "Jasny": "Light",
        "Ciemny": "Dark",

        "Prędkość": "Speed",
        "Przepływ powietrza": "Air flow",
        "ECM (silnik)": "ECM (engine)",
        "TCM (skrzynia)": "TCM (gearbox)",
        "CEM (centralny)": "CEM (central)",
        "BCM (hamulce)": "BCM (brakes)",
        "SRS (poduszki)": "SRS (airbags)",
        "PSCM (wspomaganie)": "PSCM (power steering)",
        "PBM (hamulec postojowy)": "PBM (parking brake)",
        "DIM (zegary)": "DIM (instrument cluster)",
        "SAS (kąt skrętu)": "SAS (steering angle)",
        "PAM (parkowanie)": "PAM (parking assist)",
        "CCM (klimatyzacja)": "CCM (climate)",
        "CPM (ogrzewanie)": "CPM (parking heater)",
        "DDM (drzwi kierowcy)": "DDM (driver door)",
        "PDM (drzwi pasażera)": "PDM (passenger door)",
        "PSM (fotele)": "PSM (seats)",
        "TRM (przyczepa)": "TRM (trailer)",
        "PHM (telefon)": "PHM (phone)",
        "RDCM (AWD)": "RDCM (AWD)",
        "ACCM (tempomat)": "ACCM (cruise control)",
        "KVM (keyless)": "KVM (keyless)",
        "AUD (audio)": "AUD (audio)",
        "Regeneracja DPF": "DPF regeneration",
        "V70 P3": "V70 P3",
        "2.0 D3": "2.0 D3",

        "Pełna diagnostyka w toku…": "Full diagnostics in progress...",

        "Odczyt: %@": "Read: %@",
        "Nie udało się odczytać DID": "Failed to read DID",
        "Zapis wysłany: %@": "Write sent: %@",
        "Przywrócono oryginalną wartość": "Original value restored",

        "Brak zapamiętanego adaptera — wybierz urządzenie z listy": "No remembered adapter — choose a device from the list",
        "Timeout: nie połączono automatycznie z adapterem w ciągu 16 s": "Timeout: no automatic connection to the adapter within 16 s",
        "Rozpoczynam łączenie i inicjalizację adaptera...": "Starting connection and adapter initialization...",
        "Timeout: nie połączono z adapterem w ciągu 12 s — sprawdź dziennik powyżej": "Timeout: no connection to the adapter within 12 s — check the log above",
        "Inicjalizuję adapter (ATZ, ATE0, ATL0, ATS0, ATH1, ATCAF1)...": "Initializing adapter (ATZ, ATE0, ATL0, ATS0, ATH1, ATCAF1)...",
        "Adapter gotowy, uruchamiam odczyt telemetrii": "Adapter ready, starting telemetry polling",
        "Inicjalizacja adaptera nie powiodła się: %@": "Adapter initialization failed: %@",
        "Adapter nie odpowiada jak urządzenie ELM/STN — rozłączam": "Adapter does not respond like an ELM/STN device — disconnecting",
        "Odczyt DID wymaga połączenia z adapterem": "Reading a DID requires an adapter connection",
        "%@ DID %@ -> %@": "%@ DID %@ -> %@",
        "%@ DID %@ -> brak odpowiedzi na HS-CAN i MS-CAN": "%@ DID %@ -> no response on HS-CAN and MS-CAN",
        "Wykryto %d obsługiwanych parametrów OBD (Mode 01)": "Detected %d supported OBD parameters (Mode 01)",
        "ECU nie raportuje wsparcia OBD dla PID: %@": "ECU does not report OBD support for PIDs: %@",
        "Brak błędów OBD": "No OBD faults",
        "Odczytano %d błędów": "Read %d faults",
        "Wysłano kasowanie błędów (Mode 04)": "Fault clearing sent (Mode 04)",
        "Brak błędów w module %@": "No faults in module %@",
        "Odczyt modułu wymaga połączenia z adapterem": "Reading a module requires an adapter connection",
        "Odczytano %d błędów w module %@": "Read %d faults in module %@",
        "Moduł %@ nie odpowiada na HS-CAN ani MS-CAN": "Module %@ does not respond on HS-CAN or MS-CAN",
        "Pełna diagnostyka wymaga połączenia z adapterem": "Full diagnostics require an adapter connection",
        "Pełna diagnostyka: OBD %@ -> %d błędów": "Full diagnostics: OBD %@ -> %d faults",
        "Pełna diagnostyka: OBD %@ -> %@": "Full diagnostics: OBD %@ -> %@",
        "bieżące": "current",
        "Pełna diagnostyka: %@ -> %d błędów": "Full diagnostics: %@ -> %d faults",
        "Pełna diagnostyka: %@ -> brak odpowiedzi": "Full diagnostics: %@ -> no response",
        "Pełna diagnostyka ukończona — brak błędów": "Full diagnostics complete — no faults",
        "Pełna diagnostyka ukończona — %d błędów": "Full diagnostics complete — %d faults",
        "Wysłano kasowanie błędów w module %@": "Fault clearing sent for module %@",
        "Skan DID wymaga połączenia z adapterem": "DID scan requires an adapter connection",
        "Szybki test DID %@: %@": "Quick DID test %@: %@",
        "DID %@ -> brak odpowiedzi": "DID %@ -> no response",
        "DID %@ -> %@": "DID %@ -> %@",
        "Skanuję DID %@ (0x%@) po %@": "Scanning DIDs %@ (0x%@) on %@",
        "Skan DID przerwany — rozłączono adapter": "DID scan aborted — adapter disconnected",
        "Skan DID %@ zakończony, znaleziono %d odpowiedzi": "DID scan %@ complete, %d responses found",
        "CPM nie odpowiada na HS-CAN, próbuję MS-CAN (STP 53)...": "CPM does not respond on HS-CAN, trying MS-CAN (STP 53)...",
        "Skonfiguruj DID DPF": "Configure DPF DID",
        "Nieprawidłowy zapis — DID lub wartość nie są bajtami HEX": "Invalid write — DID or value are not HEX bytes",
        "Nowa wartość ma %d bajtów, a oryginał %d. Odmowa zapisu.": "New value has %d bytes, original has %d. Write refused.",
        " — UWAGA: odczyt zwrotny %@ różni się od zapisanej wartości": " — WARNING: read-back %@ differs from the written value",
        " — zweryfikowano odczytem zwrotnym": " — verified by read-back",
        "Brak kopii oryginalnej wartości": "No backup of the original value",
        "Kopia oryginalnej wartości jest nieprawidłowa": "Original value backup is invalid",
        "Skonfiguruj komendę SRI w ustawieniach": "Configure the SRI command in settings",
        "Wysłano reset interwału serwisowego": "Service interval reset sent",
        "Niskie napięcie akumulatora: %.1f V": "Low battery voltage: %.1f V",
        "Wysoka temperatura płynu: %.0f °C": "High coolant temperature: %.0f °C",
        "Nowy błąd %@: %@": "New fault %@: %@",
        "Nowy błąd %@": "New fault %@",
        "potwierdzony": "confirmed",
        "oczekujący": "pending",
        "Nadmierne doładowanie turbosprężarki": "Turbocharger overboost",
        "Zbyt niskie ciśnienie doładowania": "Boost pressure too low",
        "Niewystarczający przepływ EGR": "Insufficient EGR flow",
        "Skuteczność katalizatora poniżej progu": "Catalyst efficiency below threshold",
        "Zbyt niskie ciśnienie paliwa": "Fuel pressure too low",
        "Termostat — temperatura poniżej progu": "Thermostat — temperature below threshold",
        "Obwód czujnika temperatury płynu": "Coolant temperature sensor circuit",
        "Obwód czujnika położenia wału": "Crankshaft position sensor circuit",
        "Czas trwania regeneracji DPF": "DPF regeneration duration",
        "Kod diagnostyczny %@": "Diagnostic code %@",
        "Zapis zablokowany. Wyłącz tryb tylko do odczytu w zakładce Serwis.": "Write blocked. Disable read-only mode in the Service tab.",
        "conditionsNotCorrect (np. za mało paliwa / niskie napięcie)": "conditionsNotCorrect (e.g. low fuel / low voltage)",
        "Potwierdzenie UDS: %@": "UDS confirmation: %@",
        "Błąd UDS 0x%02X – %@": "UDS error 0x%02X – %@",
        "nieznany kod": "unknown code",
        "Brak jednoznacznej odpowiedzi UDS": "No unambiguous UDS response",

        "Włącz Bluetooth, aby skanować": "Enable Bluetooth to scan",
        "Skanuję urządzenia BLE (wszystkie, bez filtra usług)...": "Scanning BLE devices (all, without service filter)...",
        "Wyczyszczono listę urządzeń, dziennik i zapamiętany adapter": "Cleared device list, log and remembered adapter",
        "Nie można połączyć — Bluetooth jest wyłączony": "Cannot connect — Bluetooth is off",
        "Łączenie z %@ (%@)...": "Connecting to %@ (%@)...",
        "Nasłuch ATMA włączony (MS-CAN)": "ATMA monitoring enabled (MS-CAN)",
        "Nasłuch zatrzymany": "Monitoring stopped",
        "Włącz Bluetooth, aby połączyć się automatycznie": "Enable Bluetooth to connect automatically",
        "Połączenie jest już nawiązywane lub aktywne": "Connection is already in progress or active",
        "Wyszukuję zapamiętany adapter i łączę automatycznie...": "Searching for the remembered adapter and connecting automatically...",
        "Nie znaleziono adaptera vLinker MC+ w ciągu 15 s — sprawdź zasilanie adaptera i spróbuj ponownie": "vLinker MC+ adapter not found within 15 s — check adapter power and try again",
        "Brak zgody na Bluetooth — sprawdź Ustawienia > Prywatność > Bluetooth": "Bluetooth permission missing — check Settings > Privacy > Bluetooth",
        "Znaleziono: %@, RSSI %@ dBm, usługi: %@": "Found: %@, RSSI %@ dBm, services: %@",
        "Automatyczne łączenie z %@": "Auto-connecting to %@",
        "Połączono BLE z %@ (%@), pobieram usługi...": "Connected BLE to %@ (%@), discovering services...",
        "Nie udało się połączyć z %@: %@": "Failed to connect to %@: %@",
        "Połączenie zostało zerwane: %@": "Connection dropped: %@",
        "Połączenie utracone": "Connection lost",
        "Automatyczne ponowne łączenie za 1,5 s...": "Auto-reconnecting in 1.5 s...",
        "Błąd pobierania usług: %@": "Service discovery failed: %@",
        "Usługi BLE: %@": "BLE services: %@",
        "Wykryto usługę %@, pobieram charakterystyki %@ i %@...": "Found service %@, discovering characteristics %@ and %@...",
        "Nie znaleziono usługi %@, sprawdzam wszystkie charakterystyki...": "Service %@ not found, checking all characteristics...",
        "Błąd pobierania charakterystyk: %@": "Characteristic discovery failed: %@",
        "Charakterystyka powiadomień: %@": "Notification characteristic: %@",
        "Brak charakterystyki powiadomień (szukano %@ lub notify)": "No notification characteristic (looked for %@ or notify)",
        "Czekam na aktywację powiadomień %@...": "Waiting for notification activation %@...",
        "Subskrypcja powiadomień %@ nie powiodła się: %@": "Notification subscription %@ failed: %@",
        "Subskrypcja powiadomień %@ aktywna": "Notification subscription %@ active",
        "Połączono i skonfigurowano %@": "Connected and configured %@",
        "Błąd zapisu %@: %@": "Write error %@: %@",
        "Stan Bluetooth: %@": "Bluetooth state: %@",
        "brak": "none",
        "resetowanie": "resetting",
        "nieobsługiwany na tym urządzeniu": "unsupported on this device",
        "brak uprawnień": "no permission",
        "brak błędu": "no error",
        "włączony": "on",
        "adapterem": "the adapter",
        "Charakterystyki %@: %@": "Characteristics %@: %@",
        "Charakterystyka zapisu: %@ (%@)": "Write characteristic: %@ (%@)",
        "write": "write",
        "brak write": "no write",
        "Brak charakterystyki zapisu (szukano %@ lub write/writeWithoutResponse)": "No write characteristic (looked for %@ or write/writeWithoutResponse)",

        "Błąd wyrażenia napięcia": "Voltage expression error",
        "Nie rozpoznano napięcia": "Voltage not recognized",
        "Nieprawidłowa wartość napięcia": "Invalid voltage value",
        "Bluetooth jest niedostępny": "Bluetooth is unavailable",
        "Brak połączenia z adapterem": "No adapter connection",
        "Brak charakterystyki zapisu BLE": "No BLE write characteristic",
        "Przekroczono czas oczekiwania na odpowiedź": "Response timeout",

        "Sprawdź napięcie akumulatora": "Check battery voltage",
        "Odczytuje napięcie akumulatora z adaptera.": "Reads battery voltage from the adapter.",
        "Napięcie akumulatora: %.1f V": "Battery voltage: %.1f V",
        "Sprawdź napięcie akumulatora w %@": "Check battery voltage in %@",
    ]
}
