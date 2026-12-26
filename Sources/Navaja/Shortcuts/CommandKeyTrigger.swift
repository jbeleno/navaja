import AppKit

/// El disparador de KeyClu con la tecla ⌘ sola:
/// - toque + pulsar y **mantener** → se muestra mientras la sostienes; al soltar, se cierra.
/// - tres toques rápidos → se abre fijo (o se cierra si ya estaba abierto).
/// Pulsar ⌘ junto a otra tecla (⌘C, ⌘⇧…) no cuenta. Necesita Accesibilidad.
@MainActor
final class CommandKeyTrigger {
    struct Actions {
        let holdBegan: () -> Void
        let holdEnded: () -> Void
        let toggle: () -> Void
    }

    /// Espera antes de mostrar al mantener, para que el triple toque no parpadee.
    private static let holdDelay: Duration = .milliseconds(150)
    private let actions: Actions

    private var taps = CommandTaps()
    private var isHolding = false
    private var holdShown = false
    private var holdTask: Task<Void, Never>?
    private var monitors: [Any] = []

    init(actions: Actions) {
        self.actions = actions
    }

    func start() {
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }) {
            monitors.append(global)
        }
        // El global no ve los eventos de nuestras propias ventanas.
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return event
        }) {
            monitors.append(local)
        }
    }

    func handle(_ event: NSEvent) {
        guard event.type == .flagsChanged else {
            // Con los atajos ya a la vista se puede probar uno sin que se cierren.
            if !holdShown {
                endHold()
                taps.reset()
            }
            return
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .function, .numericPad])

        if flags == .command {
            switch taps.down(at: Date()) {
            case .hold: beginHold()
            case .toggle: actions.toggle()
            case .none: break
            }
        } else if flags.isEmpty, taps.isDown {
            let wasHeld = holdShown
            endHold()
            taps.up(at: Date(), wasHeld: wasHeld)
        } else {
            endHold()
            taps.reset()
        }
    }

    private func beginHold() {
        isHolding = true
        holdTask = Task {
            try? await Task.sleep(for: Self.holdDelay)
            guard !Task.isCancelled, isHolding else { return }
            holdShown = true
            actions.holdBegan()
        }
    }

    private func endHold() {
        holdTask?.cancel()
        holdTask = nil
        if holdShown { actions.holdEnded() }
        isHolding = false
        holdShown = false
    }
}
