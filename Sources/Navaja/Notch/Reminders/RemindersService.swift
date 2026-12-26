import Foundation

/// Los recordatorios que enseña el notch: hoy y atrasados. Los recién marcados
/// se quedan un momento, tachados, por si el clic fue sin querer.
@MainActor
final class RemindersService: ObservableObject {
    struct Item: Identifiable, Equatable, Sendable {
        let id: String
        let title: String
        let due: Date?
        let hasTime: Bool
        var isDone = false

        /// Uno sin hora vence cuando acaba el día.
        func isOverdue(at now: Date = Date()) -> Bool {
            guard let due else { return false }
            return hasTime ? due < now : due < Calendar.current.startOfDay(for: now)
        }
    }

    enum Access {
        case unknown, granted, denied
    }

    @Published private(set) var items: [Item] = []
    @Published private(set) var access: Access
    /// «Apuntado para mañana, 9:30»: lo nuevo no siempre es de hoy y no se vería en la lista.
    @Published private(set) var confirmation: String?
    /// Lo que se está escribiendo: si el notch se cierra a medias, sigue ahí al volver.
    @Published var draft = ""

    private let book: any ReminderBook
    private let undoTime: Duration
    private var pending: [Item] = []
    private var justDone: [String: Item] = [:]
    private var undoTasks: [String: Task<Void, Never>] = [:]
    private var confirmationTask: Task<Void, Never>?

    init(book: any ReminderBook = SystemReminders(), undoTime: Duration = .seconds(4)) {
        self.book = book
        self.undoTime = undoTime
        access = book.access
        book.onChange = { [weak self] in self?.refresh() }
    }

    func requestAccess() {
        Task {
            await book.requestAccess()
            refresh()
        }
    }

    /// También mira el permiso: se puede dar o quitar en Ajustes con Navaja abierta.
    @discardableResult
    func refresh() -> Task<Void, Never>? {
        access = book.access
        guard access == .granted else { return nil }
        return Task {
            pending = await book.pending()
            rebuild()
        }
    }

    /// Marcar como hecho o, mientras sigue tachado, volver atrás.
    func toggle(_ item: Item) {
        var changed = item
        changed.isDone.toggle()
        do {
            try book.setCompleted(changed.isDone, id: item.id)
        } catch {
            Toast.show("No se pudo cambiar «\(item.title)»", kind: .warning)
            return
        }
        undoTasks.removeValue(forKey: item.id)?.cancel()
        pending.removeAll { $0.id == item.id }
        if changed.isDone {
            justDone[item.id] = changed
            undoTasks[item.id] = Task {
                try? await Task.sleep(for: undoTime)
                guard !Task.isCancelled else { return }
                justDone[item.id] = nil
                undoTasks[item.id] = nil
                rebuild()
            }
        } else {
            justDone[item.id] = nil
            pending.append(changed)
        }
        rebuild()
    }

    /// Apunta lo que hay en `draft`. Si no se puede, lo escrito se queda.
    func addDraft() {
        guard let phrase = ReminderPhrase(draft) else { return }
        do {
            try book.add(title: phrase.title, due: phrase.due)
        } catch {
            Toast.show("No se pudo apuntar en Recordatorios", kind: .warning)
            return
        }
        draft = ""
        confirm("Apuntado para \(phrase.dueText())")
        refresh()
    }

    private func confirm(_ text: String) {
        confirmation = text
        VoiceOver.announce(text)
        confirmationTask?.cancel()
        confirmationTask = Task {
            try? await Task.sleep(for: undoTime)
            if !Task.isCancelled { confirmation = nil }
        }
    }

    private func rebuild() {
        let all = pending.filter { justDone[$0.id] == nil } + justDone.values
        let sorted = all.sorted { ($0.due ?? .distantFuture, $0.title) < ($1.due ?? .distantFuture, $1.title) }
        if sorted != items { items = sorted }
    }
}
