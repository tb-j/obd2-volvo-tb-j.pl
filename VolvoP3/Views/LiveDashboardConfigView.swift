import SwiftUI

struct LiveDashboardConfigView: View {
    @EnvironmentObject private var settings: SettingsRepository

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                hintCard
                dpfCard
                injectionCard
                airCard
            }
            .padding(16)
        }
        .background(Color.volvoBackground)
        .navigationTitle("Pomiary (DID)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hintCard: some View {
        Text("Puste pole wyłącza odczyt. Wartości oznaczone „zadane” i korekty wtryskiwaczy wymagają DID-ów producenta — znajdziesz je podsłuchem (Sniffer) dla swojego ECU. DID sadzy DPF konfiguruje się w zakładce Serwis.")
            .font(.caption)
            .foregroundStyle(Color.volvoMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.volvoSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var dpfCard: some View {
        configCard("DPF i temperatury") {
            didField("DID EGT przed DPF", stringBinding(\.egt1Did))
            didField("DID EGT za DPF", stringBinding(\.egt2Did))
            scaleField("Mnożnik EGT", doubleBinding(\.egtScale))
            didField("DID dystansu od regeneracji", stringBinding(\.regenDistanceDid))
            scaleField("Mnożnik dystansu", doubleBinding(\.regenDistanceScale))
        }
    }

    private var injectionCard: some View {
        configCard("Wtrysk i paliwo") {
            didField("DID ciśnienia zadanego (FRP)", stringBinding(\.frpRequestedDid))
            scaleField("Mnożnik ciśnienia", doubleBinding(\.frpRequestedScale))
            didField("DID korekty cyl. 1", stringBinding(\.injectorDid1))
            didField("DID korekty cyl. 2", stringBinding(\.injectorDid2))
            didField("DID korekty cyl. 3", stringBinding(\.injectorDid3))
            didField("DID korekty cyl. 4", stringBinding(\.injectorDid4))
            scaleField("Mnożnik korekt", doubleBinding(\.injectorScale))
        }
    }

    private var airCard: some View {
        configCard("Doładowanie i powietrze") {
            didField("DID doładowania zadanego (MAP)", stringBinding(\.mapRequestedDid))
            scaleField("Mnożnik doładowania", doubleBinding(\.mapRequestedScale))
            didField("DID pozycji EGR (rzeczywistej)", stringBinding(\.egrActualDid))
            scaleField("Mnożnik EGR", doubleBinding(\.egrActualScale))
        }
    }

    private func configCard<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func didField(_ label: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            TextField("np. 22 F1 2A", text: text)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(10)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func scaleField(_ label: String, _ value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.volvoMuted)
            TextField(label, value: value, format: .number)
                .keyboardType(.decimalPad)
                .padding(10)
                .background(Color.volvoSurfaceVariant, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func stringBinding(
        _ keyPath: WritableKeyPath<LiveDashboardConfig, String>
    ) -> Binding<String> {
        Binding(
            get: { settings.dashboardConfig[keyPath: keyPath] },
            set: { settings.dashboardConfig[keyPath: keyPath] = $0 }
        )
    }

    private func doubleBinding(
        _ keyPath: WritableKeyPath<LiveDashboardConfig, Double>
    ) -> Binding<Double> {
        Binding(
            get: { settings.dashboardConfig[keyPath: keyPath] },
            set: { settings.dashboardConfig[keyPath: keyPath] = $0 }
        )
    }

}
