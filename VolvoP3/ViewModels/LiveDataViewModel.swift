import Foundation
import Combine

@MainActor
final class LiveDataViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var telemetry = TelemetryData()
    @Published var connectionState: ConnectionState = .disconnected
    @Published var activeBus: ActiveBus = .none
    @Published var isRecording = false
    @Published var isTripPaused = false
    @Published var hasTripData = false
    @Published private(set) var chartSeries: [LiveMetric: [Double]] = [:]

    private var cancellables = Set<AnyCancellable>()
    private let maxChartSamples = 120

    init(repository: VolvoP3Repository) {
        self.repository = repository
        repository.$telemetry.assign(to: &$telemetry)
        repository.$connectionState.assign(to: &$connectionState)
        repository.$activeBus.assign(to: &$activeBus)
        repository.$isRecording.assign(to: &$isRecording)
        repository.$isTripPaused.assign(to: &$isTripPaused)
        repository.$hasTripData.assign(to: &$hasTripData)

        repository.$telemetry
            .sink { [weak self] in self?.recordSample($0) }
            .store(in: &cancellables)
        repository.$connectionState
            .sink { [weak self] state in
                guard let self, state == .disconnected else { return }
                self.chartSeries.removeAll()
            }
            .store(in: &cancellables)
    }

    func ensurePolling() {
        if connectionState == .connected {
            repository.startPolling()
        }
    }

    func toggleRecording() {
        if isRecording {
            repository.stopTrip()
        } else {
            repository.startTrip()
        }
    }

    func toggleTripPause() {
        guard isRecording else { return }
        repository.setTripPaused(!isTripPaused)
    }

    func tripCsv() -> String {
        repository.exportTripCsv()
    }

    func samples(for metric: LiveMetric) -> [Double] {
        chartSeries[metric] ?? []
    }

    private func recordSample(_ telemetry: TelemetryData) {
        let values: [LiveMetric: Double?] = [
            .coolantTemp: telemetry.coolantTempC,
            .rpm: telemetry.rpm.map { Double($0) },
            .speed: telemetry.speedKmh.map { Double($0) },
            .intakeTemp: telemetry.intakeTempC,
            .outsideTemp: telemetry.outsideTempC,
            .oilTemp: telemetry.oilTempC,
            .map: telemetry.mapKpa,
            .maf: telemetry.mafGs,
            .throttle: telemetry.throttlePct,
            .engineLoad: telemetry.engineLoadPct,
            .fuelLevel: telemetry.fuelLevelPct,
            .batteryVoltage: telemetry.voltage,
            .batteryCurrent: telemetry.batteryCurrentA,
            .baro: telemetry.baroKpa,
            .fuelPressure: telemetry.fuelPressureKpa,
            .fuelRailPressure: telemetry.fuelRailPressureKpa,
            .egr: telemetry.egrPct,
            .egt1: telemetry.egt1C,
            .egt2: telemetry.egt2C,
            .accelerator: telemetry.acceleratorPedalPct,
            .torque: telemetry.torquePct,
            .fuelRate: telemetry.engineFuelRateLph,
            .timingAdvance: telemetry.timingAdvanceDeg,
            .controlVoltage: telemetry.controlModuleVoltage,
            .shortFuelTrim: telemetry.shortFuelTrimPct,
            .longFuelTrim: telemetry.longFuelTrimPct
        ]

        for (metric, optionalValue) in values {
            guard let value = optionalValue else { continue }
            var series = chartSeries[metric] ?? []
            series.append(value)
            if series.count > maxChartSamples {
                series.removeFirst(series.count - maxChartSamples)
            }
            chartSeries[metric] = series
        }
    }
}
