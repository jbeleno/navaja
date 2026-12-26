import SwiftUI
import XCTest
@testable import Navaja

/// La lista se mide pintada en el notch abierto, que es donde una fila puede quedar cortada.
@MainActor
final class RemindersLayoutTests: XCTestCase {
    private func makeReminders(_ count: Int) async -> RemindersService {
        let today = Calendar.current.startOfDay(for: Date())
        let service = RemindersService(book: MemoryReminders((0..<count).map { .init(id: "\($0)", title: "Recordatorio \($0)", due: today, hasTime: false) }))
        await service.refresh()?.value
        return service
    }

    func testOnlyWholeRowsAreShownOnAnyScreen() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let services = NotchServices.isolated(in: root, reminders: await makeReminders(9))
        // Sin notch, y los de 14 pulgadas con la resolución de siempre y con «más espacio».
        for notchHeight: CGFloat in [24, 32, 38] {
            let model = NotchModel(geometry: NotchGeometry(screenFrame: NSRect(x: 0, y: 0, width: 1512, height: 982), notchSize: CGSize(width: 190, height: notchHeight)))
            model.tab = .reminders
            let view = NSHostingView(rootView: NotchExpandedView(model: model, services: services, collapse: {}))
            view.frame = NSRect(origin: .zero, size: NotchGeometry.expandedSize)
            view.layoutSubtreeIfNeeded()
            let list = try XCTUnwrap(view.firstDescendant(NSScrollView.self), "notch de \(notchHeight)")
            let rows = list.frame.height / RemindersCard.rowHeight
            XCTAssertEqual(rows, CGFloat(RemindersCard.visibleRows), accuracy: 0.01, "notch de \(notchHeight)")
            XCTAssertLessThanOrEqual(view.fittingSize.height, NotchGeometry.expandedSize.height, "notch de \(notchHeight)")
        }
    }

    func testSaysHowManyDoNotFit() async {
        for (count, text) in [(0, nil), (4, nil), (5, "y 1 más"), (9, "y 5 más")] {
            let reminders = await makeReminders(count)
            XCTAssertEqual(RemindersCard.detail(reminders), text)
        }
        // Al apuntar uno, primero para cuándo ha quedado.
        let reminders = await makeReminders(9)
        reminders.draft = "llamar mañana"
        reminders.addDraft()
        XCTAssertEqual(RemindersCard.detail(reminders), "Apuntado para mañana")
    }
}

private extension NSView {
    func firstDescendant<View: NSView>(_ type: View.Type) -> View? {
        subviews.lazy.compactMap { $0 as? View ?? $0.firstDescendant(type) }.first
    }
}
