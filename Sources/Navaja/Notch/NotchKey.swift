import AppKit
import Carbon.HIToolbox

/// Lo que hace cada tecla con el notch abierto desde el teclado.
@MainActor
enum NotchKey: Equatable {
    case close
    case move(Int)
    case tab(NotchModel.Tab)
    case playPause
    case write

    /// - Parameter isWriting: con el cursor en un campo, las letras son del campo y solo Esc es del notch.
    init?(_ event: NSEvent, tab: NotchModel.Tab, isWriting: Bool) {
        if Int(event.keyCode) == kVK_Escape {
            self = .close
            return
        }
        guard !isWriting, event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return nil }
        switch Int(event.keyCode) {
        case kVK_LeftArrow: self = .move(-1)
        case kVK_RightArrow: self = .move(1)
        case kVK_Space where tab == .music: self = .playPause
        case kVK_Return where tab == .reminders: self = .write
        default:
            guard let number = event.charactersIgnoringModifiers.flatMap(Int.init), NotchModel.tabs.indices.contains(number - 1) else { return nil }
            self = .tab(NotchModel.tabs[number - 1])
        }
    }
}
