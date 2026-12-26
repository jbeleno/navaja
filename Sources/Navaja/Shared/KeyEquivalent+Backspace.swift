import SwiftUI

extension KeyEquivalent {
    /// La tecla ⌫. `.delete` es el carácter 8 y la tecla manda el 127: con él no llega.
    static let backspace = KeyEquivalent("\u{7F}")
}
