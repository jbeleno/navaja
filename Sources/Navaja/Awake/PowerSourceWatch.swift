import Foundation
import IOKit.ps

/// Avisa en el hilo principal cada vez que cambia la fuente de energía.
/// Al soltarlo deja de avisar: IOKit guarda un puntero suelto y, sin quitar la
/// fuente del run loop, llamaría a un objeto que ya no existe.
final class PowerSourceWatch {
    private final class Handler: Sendable {
        let onChange: @MainActor @Sendable () -> Void
        init(_ onChange: @escaping @MainActor @Sendable () -> Void) { self.onChange = onChange }
    }

    let source: CFRunLoopSource
    private let handler: Unmanaged<Handler>

    init?(onChange: @escaping @MainActor @Sendable () -> Void) {
        let handler = Unmanaged.passRetained(Handler(onChange))
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let handler = Unmanaged<Handler>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { handler.onChange() }
        }, handler.toOpaque())?.takeRetainedValue() else {
            handler.release()
            return nil
        }
        self.source = source
        self.handler = handler
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
    }

    deinit {
        CFRunLoopSourceInvalidate(source)
        handler.release()
    }
}
