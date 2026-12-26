import AppKit
import UniformTypeIdentifiers

/// Los diálogos para elegir un personaje que no está en el menú: buscarlo por
/// nombre o añadir un GIF.
@MainActor
enum CharacterPicker {
    typealias Choice = (line: CharacterLine, stage: Int)

    /// Por nombre, entre todos los Pokémon y la galería de Petdex.
    static func search() async -> Choice? {
        let (response, query) = await ask("¿A quién quieres?", "Un Pokémon (nombre o número) o cualquier personaje: goku, gojo, shrek, messi…",
                                          placeholder: "goku", buttons: ["Buscar", "Cancelar"])
        guard response == .alertFirstButtonReturn, !query.isEmpty else { return nil }
        async let pokemon = PokeAPI.resolve(query)
        async let others = PetdexGallery.search(query)
        var choices: [(title: String, choice: Choice)] = []
        if let found = await pokemon { choices.append(("\(found.line.names[found.stage]) · Pokémon", found)) }
        choices += await others.prefix(40).map { ($0.names[0], ($0, 0)) }
        guard choices.count > 1 else {
            if choices.isEmpty { Toast.show("No encuentro «\(query)»", kind: .warning) }
            return choices.first?.choice
        }
        return await pick(from: choices)
    }

    /// Dentro de una tarea, `runModal` pararía todas las del hilo principal mientras el diálogo siga
    /// abierto: ni se borraría la contraseña copiada ni se bloquearía la bóveda.
    private static func runModal(_ dialog: NSAlert) async -> NSApplication.ModalResponse {
        await onRunLoop { NSApp.activate(); return dialog.runModal() }
    }

    static func onRunLoop<Result: Sendable>(_ body: @escaping @MainActor () -> Result) async -> Result {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform { MainActor.assumeIsolated { continuation.resume(returning: body()) } }
        }
    }

    private static func pick(from choices: [(title: String, choice: Choice)]) async -> Choice? {
        let alert = NSAlert()
        alert.messageText = "Hay \(choices.count) que se parecen"
        alert.informativeText = "Los dibujan aficionados: si uno no te convence, prueba otro."
        let list = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 260, height: 26))
        // Con `addItems` los nombres repetidos se pierden.
        for (title, _) in choices { list.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: "")) }
        alert.accessoryView = list
        alert.addButton(withTitle: "Elegir")
        alert.addButton(withTitle: "Cancelar")
        guard await runModal(alert) == .alertFirstButtonReturn else { return nil }
        return choices[max(list.indexOfSelectedItem, 0)].choice
    }

    /// Un GIF de un enlace o de un archivo.
    static func addGif() async -> CharacterLine? {
        let copied = NSPasteboard.general.string(forType: .string).flatMap { $0.hasPrefix("https://") && $0.count < 500 ? $0 : nil }
        let (response, link) = await ask("Añadir un GIF", "Pega el enlace de Giphy, de Tenor o del propio .gif, o elige un archivo. Los que tienen el fondo transparente quedan mejor.",
                                         text: copied ?? "", placeholder: "https://giphy.com/gifs/…", buttons: ["Añadir", "Elegir archivo…", "Cancelar"])
        do {
            switch response {
            case .alertFirstButtonReturn where !link.isEmpty: return try await GifLibrary.add(link: link)
            case .alertSecondButtonReturn:
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.gif]
                guard await onRunLoop({ panel.runModal() }) == .OK, let file = panel.url else { return nil }
                return try GifLibrary.add(file: file)
            default: return nil
            }
        } catch GifLibrary.Failure.tooBig {
            Toast.show("Ese GIF pesa demasiado", kind: .warning)
        } catch GifLibrary.Failure.unreachable {
            Toast.show("No pude abrir ese enlace", kind: .warning)
        } catch {
            Toast.show("Ahí no hay un GIF", kind: .warning)
        }
        return nil
    }

    private static func ask(_ title: String, _ detail: String, text: String = "", placeholder: String,
                            buttons: [String]) async -> (NSApplication.ModalResponse, String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = text
        field.placeholderString = placeholder
        alert.accessoryView = field
        buttons.forEach { alert.addButton(withTitle: $0) }
        alert.window.initialFirstResponder = field
        let response = await runModal(alert)
        return (response, field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
