import EventKit

/// De dónde salen los recordatorios: la app Recordatorios o, en las pruebas, una lista en memoria.
@MainActor
protocol ReminderBook: AnyObject {
    var access: RemindersService.Access { get }
    /// Cuando algo cambia fuera de Navaja.
    var onChange: (() -> Void)? { get set }
    func requestAccess() async
    /// Los de hoy y los atrasados.
    func pending() async -> [RemindersService.Item]
    func setCompleted(_ completed: Bool, id: String) throws
    func add(title: String, due: ReminderPhrase.Due) throws
}

/// La app Recordatorios, con EventKit.
@MainActor
final class SystemReminders: ReminderBook {
    enum Failure: Error { case notFound }

    var onChange: (() -> Void)?
    private let store = EKEventStore()

    init() {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange?() }
        }
    }

    var access: RemindersService.Access {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: .granted
        case .notDetermined: .unknown
        default: .denied
        }
    }

    func requestAccess() async {
        _ = try? await store.requestFullAccessToReminders()
    }

    func pending() async -> [RemindersService.Item] {
        let endOfToday = Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: Date())
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: endOfToday, calendars: nil)
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { @Sendable reminders in
                continuation.resume(returning: (reminders ?? []).map(Self.item))
            }
        }
    }

    nonisolated private static func item(_ reminder: EKReminder) -> RemindersService.Item {
        let components = reminder.dueDateComponents
        return .init(id: reminder.calendarItemIdentifier, title: reminder.title ?? "",
                     due: components.flatMap { $0.date ?? Calendar.current.date(from: $0) }, hasTime: components?.hour != nil)
    }

    func setCompleted(_ completed: Bool, id: String) throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { throw Failure.notFound }
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
        } catch {
            reminder.reset()
            throw error
        }
    }

    /// En la lista de siempre. Con hora, avisa a esa hora.
    func add(title: String, due: ReminderPhrase.Due) throws {
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = store.defaultCalendarForNewReminders()
        let fields: Set<Calendar.Component> = due.hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
        reminder.dueDateComponents = Calendar.current.dateComponents(fields, from: due.date)
        if due.hasTime { reminder.addAlarm(EKAlarm(absoluteDate: due.date)) }
        try store.save(reminder, commit: true)
    }
}
