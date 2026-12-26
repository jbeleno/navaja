import Combine
import Foundation

/// Lo que se ve en el panel del historial: la búsqueda, el filtro, los
/// resultados y cuál está elegido. Vive lo que el panel abierto, y con él se
/// va el índice de búsqueda.
@MainActor
final class ClipboardBrowser: ObservableObject {
    @Published var query = "" {
        didSet { if query != oldValue { refresh(selectFirst: true) } }
    }
    @Published var filter = ClipFilter.all {
        didSet { if filter != oldValue { refresh(selectFirst: true) } }
    }
    @Published private(set) var results: [ClipItem] = []
    @Published private(set) var selectedID: ClipItem.ID?

    let history: ClipboardHistory
    private(set) var tokens: [String] = []
    private var index = ClipIndex()
    private var items: [ClipItem]
    private var subscription: AnyCancellable?

    init(history: ClipboardHistory) {
        self.history = history
        items = history.items
        refresh(selectFirst: true)
        // `$items` avisa antes de cambiar: lo nuevo llega en el valor.
        subscription = history.$items.dropFirst().sink { [weak self] in
            self?.items = $0
            self?.refresh(selectFirst: false)
        }
    }

    var selected: ClipItem? { results.first { $0.id == selectedID } }

    func select(_ item: ClipItem) {
        selectedID = item.id
    }

    func move(_ step: Int) {
        guard !results.isEmpty else { return }
        let current = results.firstIndex { $0.id == selectedID } ?? 0
        selectedID = results[min(max(current + step, 0), results.count - 1)].id
    }

    func nextFilter(_ step: Int) {
        let all = ClipFilter.allCases
        let current = all.firstIndex(of: filter) ?? 0
        filter = all[(current + step + all.count) % all.count]
    }

    /// El que se copia con ⌘1…⌘9.
    func item(number: Int) -> ClipItem? {
        results.indices.contains(number - 1) ? results[number - 1] : nil
    }

    func togglePin() {
        if let selected { history.togglePin(selected) }
    }

    func removeSelected() {
        if let selected { history.remove(selected) }
    }

    func undoRemove() {
        if let item = history.undoRemove() { selectedID = item.id }
    }

    /// Sin cambiar de búsqueda se queda donde estaba: en el mismo elemento o, si ya no está, en el que ocupa su sitio.
    private func refresh(selectFirst: Bool) {
        let position = results.firstIndex { $0.id == selectedID } ?? 0
        tokens = ClipSearch.tokens(query)
        results = index.search(items, tokens: tokens, filter: filter)
        if selectFirst {
            selectedID = results.first?.id
        } else if !results.contains(where: { $0.id == selectedID }) {
            selectedID = results.isEmpty ? nil : results[min(position, results.count - 1)].id
        }
    }
}
