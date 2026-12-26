import AppKit

/// Las vistas de la mascota (una por pantalla) y el ala izquierda del notch,
/// que se abre para que el personaje se pasee hasta allí.
@MainActor
final class MascotStage: ObservableObject {
    private struct Slot {
        weak var view: (any MascotFace)?
    }

    @Published private(set) var leftWingOpen = false
    /// No se pudo descargar el dibujo del personaje: mientras tanto sale la carita.
    @Published var isCharacterMissing = false
    private var slots: [Slot] = []

    func add(_ view: any MascotFace) {
        slots.removeAll { $0.view == nil }
        slots.append(Slot(view: view))
    }

    func each(_ body: (any MascotFace) -> Void) {
        slots.compactMap(\.view).forEach(body)
    }

    var characters: [CharacterLayerView] {
        slots.compactMap { $0.view as? CharacterLayerView }
    }

    var hasBlinkingFace: Bool { slots.contains { $0.view?.blinks == true } }

    /// Se giran hacia el ratón; dice si está encima de alguna.
    func follow(_ point: NSPoint) -> Bool {
        var isOver = false
        each { if $0.follow(point) { isOver = true } }
        return isOver
    }

    func openLeftWing() { leftWingOpen = true }
    func closeLeftWing() { leftWingOpen = false }

    /// Todos a su sitio y el ala cerrada, estén haciendo lo que estén haciendo.
    func comeHome() {
        characters.forEach { $0.returnHome() }
        closeLeftWing()
    }
}
