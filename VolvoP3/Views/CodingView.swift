import SwiftUI

struct CodingView: View {
    @ObservedObject var viewModel: CodingViewModel

    @State private var name = ""
    @State private var module = "726"
    @State private var did = ""
    @State private var value = ""
    @State private var bus = ActiveBusKind.msCan
    @State private var writeTarget: CodingItem?
    @State private var restoreTarget: CodingItem?
    @State private var showSriConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    addCard
                    if !viewModel.message.isEmpty {
                        Text(viewModel.message)
                            .font(.subheadline)
                            .foregroundStyle(Color.volvoMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    itemsCard
                    serviceCard
                }
                .padding(16)
            }
            .background(Color.volvoBackground)
            .navigationTitle(L10n.t("Kodowanie"))
            .alert(item: $writeTarget) { item in
                Alert(
                    title: Text(L10n.t("Potwierdź zapis")),
                    message: Text(L10n.f("Zapiszesz %@ do modułu %@, DID %@. Upewnij się, że to właściwa wartość.", item.valueHex, item.module, item.did)),
                    primaryButton: .destructive(Text(L10n.t("Zapisz"))) { viewModel.write(item) },
                    secondaryButton: .cancel()
                )
            }
            .alert(item: $restoreTarget) { item in
                Alert(
                    title: Text(L10n.t("Przywrócić oryginał?")),
                    message: Text(L10n.f("Przywróci wartość %@ w module %@.", item.originalHex ?? "", item.module)),
                    primaryButton: .destructive(Text(L10n.t("Przywróć"))) { viewModel.restore(item) },
                    secondaryButton: .cancel()
                )
            }
            .alert(L10n.t("Reset interwału serwisowego"), isPresented: $showSriConfirm) {
                Button(L10n.t("Resetuj"), role: .destructive) { viewModel.resetService() }
                Button(L10n.t("Anuluj"), role: .cancel) {}
            } message: {
                Text(L10n.t("Wyślesz skonfigurowaną komendę SRI do CEM. Wykonuj tylko przy świadomie wykonywanym serwisie."))
            }
        }
    }

    private var addCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Dodaj parametr DID"))
                .font(.headline)
            field(L10n.t("Nazwa (np. DRL)"), text: $name)
            field(L10n.t("Moduł (np. 726 / 7E0)"), text: $module)
            field(L10n.t("DID (np. 04 01)"), text: $did)
            field(L10n.t("Wartość HEX"), text: $value)
            Picker(L10n.t("Szyna"), selection: $bus) {
                Text(L10n.t("MS-CAN")).tag(ActiveBusKind.msCan)
                Text(L10n.t("HS-CAN")).tag(ActiveBusKind.hsCan)
            }
            .pickerStyle(.segmented)

            Button(L10n.t("Dodaj")) {
                viewModel.add(
                    CodingItem(
                        name: name,
                        module: module,
                        bus: bus,
                        did: did,
                        valueHex: value,
                        originalHex: nil
                    )
                )
                name = ""
                did = ""
                value = ""
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.volvoAccent)
            .disabled(name.isEmpty || did.isEmpty || value.isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var itemsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("Parametry"))
                .font(.headline)
            if viewModel.readOnly {
                Text(L10n.t("Tryb tylko do odczytu — zapisy są zablokowane."))
                    .font(.caption)
                    .foregroundStyle(Color.volvoSuccess)
            }
            if viewModel.codingItems.isEmpty {
                Text(L10n.t("Brak zapisanych parametrów"))
                    .font(.subheadline)
                    .foregroundStyle(Color.volvoMuted)
            } else {
                ForEach(viewModel.codingItems) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.name)
                                .font(.subheadline.bold())
                            Spacer()
                            Text("\(item.module) · \(item.did)")
                                .font(.caption)
                                .foregroundStyle(Color.volvoMuted)
                        }
                        Text(L10n.f("Wartość: %@", item.valueHex))
                            .font(.system(.caption, design: .monospaced))
                        if let original = item.originalHex {
                            Text(L10n.f("Kopia: %@", original))
                                .font(.caption)
                                .foregroundStyle(Color.volvoMuted)
                        }
                        HStack(spacing: 8) {
                            Button(L10n.t("Odczyt")) { viewModel.read(item) }
                                .buttonStyle(.bordered)
                            Button(L10n.t("Zapisz")) { writeTarget = item }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.volvoAccent)
                                .disabled(viewModel.readOnly)
                            if item.originalHex != nil {
                                Button(L10n.t("Przywróć")) { restoreTarget = item }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.readOnly)
                            }
                            Button(L10n.t("Usuń")) { viewModel.remove(item) }
                                .buttonStyle(.bordered)
                                .tint(.volvoError)
                        }
                        .font(.caption)
                    }
                    .padding(12)
                    .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var serviceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("Interwał serwisowy (SRI)"))
                .font(.headline)
            Text(L10n.t("Wysyła skonfigurowaną komendę UDS do CEM (0x726) po MS-CAN. Komendę ustawisz w zakładce Serwis."))
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            Button(L10n.t("Resetuj interwał serwisowy")) { showSriConfirm = true }
                .buttonStyle(.borderedProminent)
                .tint(Color.volvoError)
                .disabled(viewModel.readOnly)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func field(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            TextField(label, text: text)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(10)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
