import XCTest
@testable import Navaja

/// La app Recordatorios, en memoria.
@MainActor
final class MemoryReminders: ReminderBook {
    struct Broken: Error {}

    var access: RemindersService.Access
    var onChange: (() -> Void)?
    var isBroken = false
    private(set) var list: [RemindersService.Item]
    private(set) var completed: Set<String> = []

    init(_ items: [RemindersService.Item] = [], access: RemindersService.Access = .granted) {
        list = items
        self.access = access
    }

    func requestAccess() async { access = .granted }

    func pending() async -> [RemindersService.Item] {
        let tomorrow = Calendar.current.startOfDay(for: Date()).addingTimeInterval(24 * 3600)
        return list.filter { !completed.contains($0.id) && ($0.due ?? .distantFuture) < tomorrow }
    }

    func setCompleted(_ isCompleted: Bool, id: String) throws {
        if isBroken { throw Broken() }
        if isCompleted { completed.insert(id) } else { completed.remove(id) }
    }

    func add(title: String, due: ReminderPhrase.Due) throws {
        if isBroken { throw Broken() }
        list.append(.init(id: title, title: title, due: due.date, hasTime: due.hasTime))
    }
}

@MainActor
final class RemindersServiceTests: XCTestCase {
    private let today = Calendar.current.startOfDay(for: Date())

    private func makeBook() -> MemoryReminders {
        MemoryReminders([.init(id: "b", title: "Regar", due: today, hasTime: false),
                         .init(id: "a", title: "Pagar", due: today.addingTimeInterval(-3 * 24 * 3600), hasTime: false)])
    }

    func testOverdueComeFirst() async {
        let service = RemindersService(book: makeBook())
        await service.refresh()?.value
        XCTAssertEqual(service.items.map(\.title), ["Pagar", "Regar"])
        XCTAssertEqual(service.items.map { $0.isOverdue() }, [true, false])
    }

    func testDoneStaysCrossedOutForAMomentAndCanGoBack() async throws {
        let book = makeBook()
        let service = RemindersService(book: book, undoTime: .milliseconds(300))
        await service.refresh()?.value
        service.toggle(service.items[1])
        XCTAssertEqual(book.completed, ["b"])
        // Recordatorios avisa del cambio y ya no lo manda: sigue a la vista.
        await service.refresh()?.value
        XCTAssertEqual(service.items.map(\.isDone), [false, true])
        service.toggle(service.items[1])
        XCTAssertTrue(book.completed.isEmpty)
        XCTAssertEqual(service.items.map(\.isDone), [false, false])

        service.toggle(service.items[1])
        try await eventually { service.items.map(\.title) == ["Pagar"] }
    }

    /// Marcar, deshacer y volver a marcar: el segundo tiene su tiempo entero.
    func testMarkingAgainStartsTheUndoTimeOver() async throws {
        let service = RemindersService(book: makeBook(), undoTime: .milliseconds(600))
        await service.refresh()?.value
        service.toggle(service.items[1])
        try await Task.sleep(for: .milliseconds(400))
        service.toggle(service.items[1])
        service.toggle(service.items[1])
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(service.items.map(\.isDone), [false, true])
    }

    func testIfItCannotBeSavedNothingChanges() async {
        let book = makeBook()
        let service = RemindersService(book: book)
        await service.refresh()?.value
        book.isBroken = true
        service.toggle(service.items[0])
        XCTAssertFalse(service.items[0].isDone)
        service.draft = "algo mañana"
        service.addDraft()
        XCTAssertEqual(service.draft, "algo mañana")
        XCTAssertNil(service.confirmation)
    }

    func testAddingEmptiesTheFieldAndSaysForWhen() async throws {
        let book = MemoryReminders()
        let service = RemindersService(book: book)
        service.draft = "  "
        service.addDraft()
        XCTAssertTrue(book.list.isEmpty)
        service.draft = "llamar al banco mañana"
        service.addDraft()
        XCTAssertEqual(book.list.map(\.title), ["llamar al banco"])
        XCTAssertEqual(service.draft, "")
        XCTAssertEqual(service.confirmation, "Apuntado para mañana")
        service.draft = "comprar pan"
        service.addDraft()
        try await eventually { service.items.map(\.title) == ["comprar pan"] }
    }

    func testAskingForAccessShowsTheList() async throws {
        let book = MemoryReminders([.init(id: "a", title: "Regar", due: today, hasTime: false)], access: .unknown)
        let service = RemindersService(book: book)
        XCTAssertNil(service.refresh())
        XCTAssertTrue(service.items.isEmpty)
        service.requestAccess()
        try await eventually { service.access == .granted && service.items.count == 1 }
    }
}
