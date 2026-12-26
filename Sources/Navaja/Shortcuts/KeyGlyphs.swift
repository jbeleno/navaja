import Carbon.HIToolbox

/// Traduce lo que devuelve Accesibilidad a símbolos ⌃⌥⇧⌘.
enum KeyGlyphs {
    /// Bits de AXMenuItemCmdModifiers (AXAttributeConstants.h).
    private static let shift = 1 << 0
    private static let option = 1 << 1
    private static let control = 1 << 2
    private static let noCommand = 1 << 3

    static func modifiers(_ mask: Int) -> String {
        var result = ""
        if mask & control != 0 { result += "⌃" }
        if mask & option != 0 { result += "⌥" }
        if mask & shift != 0 { result += "⇧" }
        if mask & noCommand == 0 { result += "⌘" }
        return result
    }

    /// Teclas especiales que el menú describe con un glifo en vez de un carácter.
    static func symbol(for glyph: Int) -> String? {
        switch glyph {
        case kMenuTabRightGlyph: "⇥"
        case kMenuTabLeftGlyph: "⇤"
        case kMenuEnterGlyph: "⌅"
        case kMenuReturnGlyph, kMenuNonmarkingReturnGlyph: "↩"
        case kMenuSpaceGlyph, kMenuBlankGlyph: "Espacio"
        case kMenuDeleteLeftGlyph: "⌫"
        case kMenuDeleteRightGlyph: "⌦"
        case kMenuEscapeGlyph: "⎋"
        case kMenuLeftArrowGlyph: "←"
        case kMenuRightArrowGlyph: "→"
        case kMenuUpArrowGlyph: "↑"
        case kMenuDownArrowGlyph: "↓"
        case kMenuPageUpGlyph: "⇞"
        case kMenuPageDownGlyph: "⇟"
        case kMenuNorthwestArrowGlyph: "↖"
        case kMenuSoutheastArrowGlyph: "↘"
        case kMenuF1Glyph...kMenuF12Glyph: "F\(glyph - kMenuF1Glyph + 1)"
        default: nil
        }
    }
}
