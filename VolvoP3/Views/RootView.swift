import SwiftUI

struct RootView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var settings: SettingsRepository

    var body: some View {
        TabView {
            DashboardView(viewModel: container.dashboardVM, liveViewModel: container.liveVM)
                .tabItem { Label("Panel", systemImage: "gauge.with.dots.needle.50percent") }

            SnifferView(viewModel: container.snifferVM)
                .tabItem { Label("Sniffer", systemImage: "terminal") }

            DiagnosticsView(viewModel: container.diagnosticsVM)
                .tabItem { Label("Diagnostyka", systemImage: "wrench.and.screwdriver") }

            CodingView(viewModel: container.codingVM)
                .tabItem { Label("Kodowanie", systemImage: "slider.horizontal.3") }

            ServiceView(viewModel: container.serviceVM)
                .tabItem { Label("Serwis", systemImage: "gearshape.2") }

            SettingsView(repository: container.repository, transport: container.transport)
                .tabItem { Label("Ustawienia", systemImage: "gearshape") }
        }
        .preferredColorScheme(settings.appTheme.colorScheme)
        .task {
            NotificationManager.requestAuthorization()
            NotificationManager.removeAllPendingRequests()
        }
    }
}
