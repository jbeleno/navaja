import AppKit
import ApplicationServices

struct MenuShortcut: Identifiable, Sendable {
    let id = UUID()
    let menu: String
    let title: String
    let keys: String
}

/// Lee los atajos de la barra de menús de otra app con la API de Accesibilidad.
/// Es lo que hace KeyClu: recorre AXMenuBar → AXMenuBarItem → AXMenu → AXMenuItem
/// y lee los atributos AXMenuItemCmd*.
enum MenuShortcutReader {
    private static let maxDepth = 4

    static func read(pid: pid_t) -> [MenuShortcut] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.5)
        guard let menuBar = element(app, kAXMenuBarAttribute) else { return [] }

        var result: [MenuShortcut] = []
        // El primero es el menú Apple: lo mismo en todas las apps, se salta.
        for topItem in children(menuBar).dropFirst() {
            let menuTitle = string(topItem, kAXTitleAttribute) ?? ""
            for menu in children(topItem) {
                collect(menu, menuTitle: menuTitle, depth: 0, into: &result)
            }
        }
        return result
    }

    private static func collect(_ menu: AXUIElement, menuTitle: String, depth: Int, into result: inout [MenuShortcut]) {
        guard depth < maxDepth else { return }
        for item in children(menu) {
            let title = string(item, kAXTitleAttribute) ?? ""
            if !title.isEmpty, let keys = shortcut(of: item) {
                result.append(MenuShortcut(menu: menuTitle, title: title, keys: keys))
            }
            for submenu in children(item) {
                collect(submenu, menuTitle: menuTitle, depth: depth + 1, into: &result)
            }
        }
    }

    private static func shortcut(of item: AXUIElement) -> String? {
        let key: String
        if let char = string(item, kAXMenuItemCmdCharAttribute), let scalar = char.unicodeScalars.first,
           !CharacterSet.controlCharacters.contains(scalar) {
            key = char.uppercased()
        } else if let glyph = int(item, kAXMenuItemCmdGlyphAttribute), let symbol = KeyGlyphs.symbol(for: glyph) {
            key = symbol
        } else {
            return nil
        }
        let modifiers = int(item, kAXMenuItemCmdModifiersAttribute) ?? 0
        return KeyGlyphs.modifiers(modifiers) + key
    }

    // MARK: - Lectura de atributos

    private static func value(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var value: AnyObject?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return status == .success ? value : nil
    }

    private static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let raw = value(element, attribute), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        return (raw as! AXUIElement)
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        value(element, attribute) as? String
    }

    private static func int(_ element: AXUIElement, _ attribute: String) -> Int? {
        (value(element, attribute) as? NSNumber)?.intValue
    }
}
