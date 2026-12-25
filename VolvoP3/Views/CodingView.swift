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
            .navigationTitle("Kodowanie")
            .alert(item: $writeTarget) { item in
                Alert(
                    title: Text("Potwierdź zapis"),
                    message: Text("Zapiszesz \(item.valueHex) do modułu \(item.module), DID \(item.did). Upewnij się, że to właściwa wartość."),
                    primaryButton: .destructive(Text("Zapisz")) { viewModel.write(item) },
                    secondaryButton: .cancel()
                )
            }
            .alert(item: $restoreTarget) { item in
                Alert(
                    title: Text("Przywrócić oryginał?"),
                    message: Text("Przywróci wartość \(item.originalHex ?? "") w module \(item.module)."),
                    primaryButton: .destructive(Text("Przywróć")) { viewModel.restore(item) },
                    secondaryButton: .cancel()
                )
            }
            .alert("Reset interwału serwisowego", isPresented: $showSriConfirm) {
                Button("Resetuj", role: .destructive) { viewModel.resetService() }
                Button("Anuluj", role: .cancel) {}
            } message: {
                Text("Wyślesz skonfigurowaną komendę SRI do CEM. Wykonuj tylko przy świadomie wykonywanym serwisie.")
            }
        }
    }

    private var addCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Dodaj parametr DID")
                .font(.headline)
            field("Nazwa (np. DRL)", text: $name)
            field("Moduł (np. 726 / 7E0)", text: $module)
            field("DID (np. 04 01)", text: $did)
            field("Wartość HEX", text: $value)
            Picker("Szyna", selection: $bus) {
                Text("MS-CAN").tag(ActiveBusKind.msCan)
                Text("HS-CAN").tag(ActiveBusKind.hsCan)
            }
            .pickerStyle(.segmented)

            Button("Dodaj") {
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
            Text("Parametry")
                .font(.headline)
            if viewModel.readOnly {
                Text("Tryb tylko do odczytu — zapisy są zablokowane.")
                    .font(.caption)
                    .foregroundStyle(Color.volvoSuccess)
            }
            if viewModel.codingItems.isEmpty {
                Text("Brak zapisanych parametrów")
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
                        Text("Wartość: \(item.valueHex)")
                            .font(.system(.caption, design: .monospaced))
                        if let original = item.originalHex {
                            Text("Kopia: \(original)")
                                .font(.caption)
                                .foregroundStyle(Color.volvoMuted)
                        }
                        HStack(spacing: 8) {
                            Button("Odczyt") { viewModel.read(item) }
                                .buttonStyle(.bordered)
                            Button("Zapisz") { writeTarget = item }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.volvoAccent)
                                .disabled(viewModel.readOnly)
                            if item.originalHex != nil {
                                Button("Przywróć") { restoreTarget = item }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.readOnly)
                            }
                            Button("Usuń") { viewModel.remove(item) }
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
            Text("Interwał serwisowy (SRI)")
                .font(.headline)
            Text("Wysyła skonfigurowaną komendę UDS do CEM (0x726) po MS-CAN. Komendę ustawisz w zakładce Serwis.")
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            Button("Resetuj interwał serwisowy") { showSriConfirm = true }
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
