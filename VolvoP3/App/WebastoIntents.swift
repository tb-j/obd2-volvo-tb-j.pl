import AppIntents

struct BatteryVoltageIntent: AppIntent {
    // AppIntents metadata must be a string literal (it cannot use the in-app runtime language switch).
    static var title: LocalizedStringResource = "Sprawdź napięcie akumulatora"
    static var description = IntentDescription("Odczytuje napięcie akumulatora z adaptera.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let voltage = try await AppContainer.shared.driver.readVoltage().get()
        let text = L10n.f("Napięcie akumulatora: %.1f V", voltage)
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

struct VolvoP3Shortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: BatteryVoltageIntent(),
            phrases: [
                "Sprawdź napięcie akumulatora w \(.applicationName)"
            ],
            shortTitle: "Napięcie akumulatora",
            systemImageName: "battery.75percent"
        )
    }

    static var shortcutTileColor: ShortcutTileColor = .orange
}
