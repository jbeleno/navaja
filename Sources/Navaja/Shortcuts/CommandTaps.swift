import Foundation

/// Cuenta los toques de ⌘ sola, sin relojes ni eventos: solo a qué hora baja y sube.
/// - Un toque y pulsar otra vez empieza a mantener.
/// - El tercer toque seguido abre fijo.
/// - Cualquier otra tecla por medio (⌘C, ⌘⇧…) empieza de cero.
struct CommandTaps {
    enum Step: Equatable {
        case none, hold, toggle
    }

    static let maxTapDuration: TimeInterval = 0.3
    static let maxGap: TimeInterval = 0.4

    private var count = 0
    private var downAt: Date?
    private var lastTapAt: Date?

    var isDown: Bool { downAt != nil }

    mutating func down(at now: Date) -> Step {
        if let lastTapAt, now.timeIntervalSince(lastTapAt) > Self.maxGap { count = 0 }
        guard count == 2 else {
            downAt = now
            return count == 1 ? .hold : .none
        }
        // El tercero ya se usó: que al soltarlo no cuente como el primero de otra serie.
        reset()
        return .toggle
    }

    /// - Parameter wasHeld: mientras estaba pulsada se llegó a enseñar algo.
    mutating func up(at now: Date, wasHeld: Bool) {
        guard let downAt, now.timeIntervalSince(downAt) < Self.maxTapDuration, !wasHeld else { return reset() }
        self.downAt = nil
        count += 1
        lastTapAt = now
    }

    mutating func reset() {
        self = CommandTaps()
    }
}
