import Carbon.HIToolbox
import os

/// Atajos globales con `RegisterEventHotKey`, la misma API que usa Shottr.
/// No necesita el permiso de Accesibilidad.
@MainActor
final class HotkeyCenter {
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1
    private var eventHandler: EventHandlerRef?
    private static let log = Logger(subsystem: "com.jesusbeleno.navaja", category: "atajos")
    private static let signature: OSType = 0x4E56_4A41 // "NVJA"

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            var hotkeyID = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotkeyID
            )
            let center = Unmanaged<HotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            let id = hotkeyID.id
            // Carbon entrega los eventos en el hilo principal.
            MainActor.assumeIsolated { center.fire(id) }
            return noErr
        }, 1, &spec, context, &eventHandler)
    }

    /// macOS no dice si otra app usa ya la misma combinación.
    func register(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hotkeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotkeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            Self.log.error("No se pudo registrar el atajo con keyCode \(keyCode): \(status)")
            return
        }
        refs.append(ref)
        handlers[id] = action
    }

    private func fire(_ id: UInt32) {
        handlers[id]?()
    }
}
