import Foundation
import Combine

@MainActor
final class CodingViewModel: ObservableObject {
    let repository: VolvoP3Repository

    @Published var codingItems: [CodingItem] = []
    @Published var message = ""
    @Published var readOnly = true

    private var cancellables = Set<AnyCancellable>()

    init(repository: VolvoP3Repository) {
        self.repository = repository
        repository.settings.$codingItems.assign(to: &$codingItems)
        repository.settings.$safetySettings
            .map(\.readOnlyMode)
            .assign(to: &$readOnly)
        repository.$lastDiagnosticMessage.assign(to: &$message)
    }

    func add(_ item: CodingItem) {
        repository.settings.codingItems.append(item)
    }

    func remove(_ item: CodingItem) {
        repository.settings.codingItems.removeAll { $0.id == item.id }
    }

    func read(_ item: CodingItem) {
        Task {
            if let value = await repository.readCoding(item) {
                if let index = repository.settings.codingItems.firstIndex(where: { $0.id == item.id }) {
                    repository.settings.codingItems[index].valueHex = value
                }
                message = L10n.f("Odczyt: %@", value)
            } else {
                message = L10n.t("Nie udało się odczytać DID")
            }
        }
    }

    func write(_ item: CodingItem) {
        Task {
            let result = await repository.writeCoding(item)
            switch result {
            case .success(let raw): message = L10n.f("Zapis wysłany: %@", raw)
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    func restore(_ item: CodingItem) {
        Task {
            let result = await repository.restoreCoding(item)
            switch result {
            case .success: message = L10n.t("Przywrócono oryginalną wartość")
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    func resetService() {
        Task { await repository.resetServiceInterval() }
    }
}
