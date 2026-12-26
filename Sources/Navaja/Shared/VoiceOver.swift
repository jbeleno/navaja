import AppKit
import SwiftUI

extension View {
    /// Una fila que se pulsa entera, sin el aspecto de un botón. Para VoiceOver sí lo es.
    func pressable(isSelected: Bool = false, action: @escaping () -> Void) -> some View {
        onTapGesture(perform: action)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, action)
    }
}

@MainActor
enum VoiceOver {
    /// Lee en voz alta un aviso que solo se ve un momento.
    static func announce(_ text: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        NSAccessibility.post(element: NSApplication.shared, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}
