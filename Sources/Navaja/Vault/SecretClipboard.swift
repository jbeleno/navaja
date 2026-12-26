import AppKit

/// Copiar datos de la bóveda sin dejar rastro:
/// - se marcan como «ocultos» (`org.nspasteboard.ConcealedType`), así el
///   historial de Navaja (y Maccy, Raycast…) no los guarda, también lo que se
///   copia seleccionando texto (`SelectionCopies`);
/// - las contraseñas se borran del portapapeles a los 45 s, o al salir de Navaja, si siguen ahí.
@MainActor
enum SecretClipboard {
    private static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    private static var pending: (pasteboard: NSPasteboard, changeCount: Int)?

    static func copy(_ value: String, clearsLater: Bool, in pasteboard: NSPasteboard = .general, after delay: Duration = .seconds(45)) {
        pasteboard.clearContents()
        // La marca, primero: un historial que mire a mitad de camino ya la ve.
        pasteboard.setString("", forType: concealed)
        pasteboard.setString(value, forType: .string)
        guard clearsLater else { return }
        let changeCount = pasteboard.changeCount
        pending = (pasteboard, changeCount)
        Task {
            try? await Task.sleep(for: delay)
            if pending?.changeCount == changeCount { clearNow() }
        }
    }

    /// Borra ya la contraseña copiada, salvo que se haya copiado otra cosa después.
    static func clearNow() {
        if let pending, pending.pasteboard.changeCount == pending.changeCount { pending.pasteboard.clearContents() }
        pending = nil
    }
}

/// Con texto seleccionado, ⌘C y el menú del ratón copian sin marcas ni caducidad. Mientras `isSecret`,
/// lo que un menú acaba de copiar se vuelve a copiar como una contraseña. Lo cortado no caduca: ya no
/// está en la ficha y borrarlo sería perderlo.
@MainActor
final class SelectionCopies {
    private let pasteboard: NSPasteboard
    private var changeCount = 0
    private var observers: [any NSObjectProtocol] = []

    init(in pasteboard: NSPasteboard = .general, isSecret: @escaping @MainActor () -> Bool) {
        self.pasteboard = pasteboard
        observe(NSMenu.willSendActionNotification) { [weak self] _ in self?.changeCount = pasteboard.changeCount }
        observe(NSMenu.didSendActionNotification) { [weak self] item in
            guard let self, isSecret(), pasteboard.changeCount != changeCount, let text = pasteboard.string(forType: .string) else { return }
            SecretClipboard.copy(text, clearsLater: item?.action != #selector(NSText.cut), in: pasteboard)
        }
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func observe(_ name: Notification.Name, _ body: @escaping @MainActor (NSMenuItem?) -> Void) {
        // Sin cola: tiene que correr antes de que otra app mire el portapapeles.
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
            nonisolated(unsafe) let item = note.userInfo?["MenuItem"] as? NSMenuItem
            MainActor.assumeIsolated { body(item) }
        })
    }
}
