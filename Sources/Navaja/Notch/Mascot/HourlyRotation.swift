import Foundation

/// El modo «cada hora»: un solo temporizador para el próximo cambio (la hora
/// en punto o el minuto de evolución). Al volver de una pausa se mira si
/// cambió algo mientras tanto.
@MainActor
final class HourlyRotation {
    var onChange: ((MascotCompanion.RotationChange) -> Void)?

    private let companion: MascotCompanion
    private var timer: Timer?

    init(companion: MascotCompanion) {
        self.companion = companion
    }

    func schedule() {
        stop()
        guard companion.rotates else { return }
        if let change = companion.applyRotation() { onChange?(change) }
        let delay = companion.nextRotationChange().timeIntervalSinceNow + 0.5
        timer = .onMain(after: max(delay, 0.5), tolerance: 1) { [weak self] in self?.schedule() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
