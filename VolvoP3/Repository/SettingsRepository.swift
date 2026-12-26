import Foundation
import Combine

@MainActor
final class SettingsRepository: ObservableObject {
    @Published var config: WebastoCommandConfig {
        didSet { persist(config) }
    }
    @Published var alertSettings: AlertSettings {
        didSet { persist(alertSettings) }
    }
    @Published var codingItems: [CodingItem] {
        didSet { persist(codingItems) }
    }
    @Published var dpfConfig: DpfConfig {
        didSet { persist(dpfConfig) }
    }
    @Published var sriCommand: String {
        didSet { persist(sriCommand) }
    }
    @Published var vehicleProfile: VehicleProfile {
        didSet { persist(vehicleProfile) }
    }
    @Published var safetySettings: SafetySettings {
        didSet { persist(safetySettings) }
    }
    @Published var dashboardConfig: LiveDashboardConfig {
        didSet { persist(dashboardConfig) }
    }
    @Published var appTheme: AppTheme {
        didSet { defaults.set(appTheme.rawValue, forKey: Key.appTheme) }
    }
    @Published var language: AppLanguage {
        didSet {
            L10n.language = language
            defaults.set(language.rawValue, forKey: Key.language)
        }
    }

    private let defaults: UserDefaults
    private enum Key {
        static let config = "volvo_p3.webasto.config"
        static let alerts = "volvo_p3.alert.settings"
        static let coding = "volvo_p3.coding"
        static let dpf = "volvo_p3.dpf"
        static let sri = "volvo_p3.sri.command"
        static let vehicle = "volvo_p3.vehicle.profile"
        static let safety = "volvo_p3.safety.settings"
        static let dashboard = "volvo_p3.live.dashboard"
        static let appTheme = "volvo_p3.appearance.theme"
        static let language = "volvo_p3.appearance.language"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var decodedConfig = Self.decode(defaults, key: Key.config) ?? WebastoCommandConfig()
        if decodedConfig.batterySocDid?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            decodedConfig.batterySocDid = WebastoCommandConfig().batterySocDid
        }
        if decodedConfig.header == "726" {
            decodedConfig.header = WebastoCommandConfig().header
        }
        config = decodedConfig
        alertSettings = Self.decode(defaults, key: Key.alerts) ?? AlertSettings()
        codingItems = Self.decode(defaults, key: Key.coding) ?? []
        dpfConfig = Self.decode(defaults, key: Key.dpf) ?? DpfConfig()
        sriCommand = Self.decode(defaults, key: Key.sri) ?? ""
        vehicleProfile = Self.decode(defaults, key: Key.vehicle) ?? VehicleProfile()
        safetySettings = Self.decode(defaults, key: Key.safety) ?? SafetySettings()
        dashboardConfig = Self.decode(defaults, key: Key.dashboard) ?? LiveDashboardConfig()
        appTheme = AppTheme(rawValue: defaults.string(forKey: Key.appTheme) ?? "") ?? .dark
        let storedLanguage = defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:))
        let resolvedLanguage = storedLanguage ?? .polish
        language = resolvedLanguage
        L10n.language = resolvedLanguage
    }

    private func persist<T: Encodable>(_ value: T) {
        guard let key = currentKey(for: T.self) else { return }
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func currentKey<T>(for type: T.Type) -> String? {
        if type == WebastoCommandConfig.self { return Key.config }
        if type == AlertSettings.self { return Key.alerts }
        if type == CodingItem.self || type == [CodingItem].self { return Key.coding }
        if type == DpfConfig.self { return Key.dpf }
        if type == String.self { return Key.sri }
        if type == VehicleProfile.self { return Key.vehicle }
        if type == SafetySettings.self { return Key.safety }
        if type == LiveDashboardConfig.self { return Key.dashboard }
        return nil
    }

    private static func decode<T: Decodable>(_ defaults: UserDefaults, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
