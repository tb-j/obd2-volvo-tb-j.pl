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
        .navigationTitle(L10n.t("Pomiary (DID)"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hintCard: some View {
        Text(L10n.t("Puste pole wyłącza odczyt. Wartości oznaczone „zadane” i korekty wtryskiwaczy wymagają DID-ów producenta — znajdziesz je podsłuchem (Sniffer) dla swojego ECU. DID sadzy DPF konfiguruje się w zakładce Serwis."))
            .font(.caption)
            .foregroundStyle(Color.volvoMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.volvoSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var dpfCard: some View {
        configCard(L10n.t("DPF i temperatury")) {
            didField(L10n.t("DID EGT przed DPF"), stringBinding(\.egt1Did))
            didField(L10n.t("DID EGT za DPF"), stringBinding(\.egt2Did))
            scaleField(L10n.t("Mnożnik EGT"), doubleBinding(\.egtScale))
            didField(L10n.t("DID dystansu od regeneracji"), stringBinding(\.regenDistanceDid))
            scaleField(L10n.t("Mnożnik dystansu"), doubleBinding(\.regenDistanceScale))
        }
    }

    private var injectionCard: some View {
        configCard(L10n.t("Wtrysk i paliwo")) {
            didField(L10n.t("DID ciśnienia zadanego (FRP)"), stringBinding(\.frpRequestedDid))
            scaleField(L10n.t("Mnożnik ciśnienia"), doubleBinding(\.frpRequestedScale))
            didField(L10n.t("DID korekty cyl. 1"), stringBinding(\.injectorDid1))
            didField(L10n.t("DID korekty cyl. 2"), stringBinding(\.injectorDid2))
            didField(L10n.t("DID korekty cyl. 3"), stringBinding(\.injectorDid3))
            didField(L10n.t("DID korekty cyl. 4"), stringBinding(\.injectorDid4))
            scaleField(L10n.t("Mnożnik korekt"), doubleBinding(\.injectorScale))
        }
    }

    private var airCard: some View {
        configCard(L10n.t("Doładowanie i powietrze")) {
            didField(L10n.t("DID doładowania zadanego (MAP)"), stringBinding(\.mapRequestedDid))
            scaleField(L10n.t("Mnożnik doładowania"), doubleBinding(\.mapRequestedScale))
            didField(L10n.t("DID pozycji EGR (rzeczywistej)"), stringBinding(\.egrActualDid))
            scaleField(L10n.t("Mnożnik EGR"), doubleBinding(\.egrActualScale))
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
            TextField(L10n.t("np. 22 F1 2A"), text: text)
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
