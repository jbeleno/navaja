import AppKit

/// El menú de la mascota: clic derecho sobre ella, o «Mascota» en el menú de Navaja.
@MainActor
enum MascotMenu {
    struct Actions {
        let choose: (CharacterLine?) -> Void
        let search: () -> Void
        let addGif: () -> Void
        let fight: () -> Void
        let parade: () -> Void
        let groupsChanged: () -> Void
    }

    static func build(companion: MascotCompanion, actions: Actions) -> NSMenu {
        let menu = NSMenu()
        if let name = companion.name {
            menu.addItem(info(name, bold: true))
            menu.addItem(info(companion.progressText))
            if !companion.rotates {
                menu.addItem(info("Sube con lo que copias, las canciones, el tiempo de uso, las caricias y las peleas"))
            }
        } else {
            menu.addItem(info("Carita (sin personaje)", bold: true))
        }
        menu.addItem(.separator())

        menu.addItem(submenu("Elegir personaje", chooser(companion, actions)))
        menu.addItem(ClosureMenuItem(title: "Buscar otro por nombre…", handler: actions.search))
        menu.addItem(ClosureMenuItem(title: "Añadir un GIF…", handler: actions.addGif))
        menu.addItem(toggle("Carita (sin personaje)", companion.line == nil) { actions.choose(nil) })
        menu.addItem(.separator())

        if companion.line != nil {
            menu.addItem(ClosureMenuItem(title: "¡Pelea!", handler: actions.fight))
            menu.addItem(ClosureMenuItem(title: "Desfile", handler: actions.parade))
            menu.addItem(.separator())
        }
        menu.addItem(toggle("Uno distinto cada hora", companion.rotates) { companion.rotates.toggle() })
        let groups = NSMenu()
        for group in CharacterGroup.allCases where !CharacterCatalog.lines(in: group).isEmpty {
            groups.addItem(toggle(group.rawValue, !companion.mutedGroups.contains(group)) {
                companion.toggle(group)
                actions.groupsChanged()
            })
        }
        menu.addItem(submenu("Quiénes pueden salir", groups))
        menu.addItem(toggle("Pasear cuando no suena música", companion.walks) { companion.walks.toggle() })
        menu.addItem(toggle("Pelear de vez en cuando", companion.fights) { companion.fights.toggle() })
        return menu
    }

    private static func chooser(_ companion: MascotCompanion, _ actions: Actions) -> NSMenu {
        let menu = NSMenu()
        for group in CharacterGroup.allCases {
            var lines = CharacterCatalog.lines(in: group)
            if let current = companion.line, current.group == group, !lines.contains(current) { lines.insert(current, at: 0) }
            guard !lines.isEmpty else { continue }
            let list = NSMenu()
            for line in lines {
                let item = toggle(line.names[0], !companion.rotates && companion.line == line) { actions.choose(line) }
                if line.names.count > 1 { item.toolTip = line.names.joined(separator: " → ") }
                list.addItem(item)
            }
            if group == .own {
                list.addItem(.separator())
                list.addItem(ClosureMenuItem(title: "Abrir la carpeta para quitar o renombrar") { NSWorkspace.shared.open(GifLibrary.ownFolder) })
            }
            menu.addItem(submenu(group.rawValue, list))
        }
        return menu
    }

    private static func submenu(_ title: String, _ content: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = content
        return item
    }

    private static func toggle(_ title: String, _ isOn: Bool, _ handler: @escaping () -> Void) -> NSMenuItem {
        let item = ClosureMenuItem(title: title, handler: handler)
        item.state = isOn ? .on : .off
        return item
    }

    private static func info(_ text: String, bold: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        if bold {
            item.attributedTitle = NSAttributedString(string: text, attributes: [.font: NSFont.menuFont(ofSize: 0).withWeight(.semibold)])
        }
        item.isEnabled = false
        return item
    }
}

/// Un elemento de menú que ejecuta un bloque.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError() }

    @objc private func run() { handler() }
}

private extension NSFont {
    func withWeight(_ weight: NSFont.Weight) -> NSFont {
        .systemFont(ofSize: pointSize, weight: weight)
    }
}
