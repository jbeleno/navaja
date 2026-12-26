import AppKit

/// Las salidas del personaje: sin música y sin nada que hacer, de vez en
/// cuando se va de paseo al otro lado del notch o se pelea con otro de su grupo.
@MainActor
final class MascotOutings {
    /// Ni música ni evolución de por medio.
    var canGoOut: () -> Bool = { false }
    /// Además, sin nada más en la cabeza: solo entonces sale por su cuenta.
    var isIdle: () -> Bool = { false }
    var onWin: () -> Void = {}

    private let companion: MascotCompanion
    private let stage: MascotStage
    private let sprites: SpriteStore
    private var outing: Task<Void, Never>?
    /// Velocidad del paseo, en puntos por segundo.
    private static let walkSpeed: CGFloat = 42

    init(companion: MascotCompanion, stage: MascotStage, sprites: SpriteStore) {
        self.companion = companion
        self.stage = stage
        self.sprites = sprites
    }

    /// La próxima, dentro de un rato.
    func schedule() {
        outing?.cancel()
        guard companion.line != nil, companion.walks || companion.fights, !Motion.isReduced() else { return }
        outing = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(.random(in: 25...55)))
                guard let self, !Task.isCancelled else { return }
                guard isIdle() else { continue }
                let fights = companion.fights && (!companion.walks || .random(in: 0..<3) == 0)
                await fights ? goFight() : goForWalk()
            }
        }
    }

    func cancel() {
        outing?.cancel()
        stage.comeHome()
    }

    /// `navaja://mascota?paseo=1`, o «Desfile» en el menú.
    func startParade() { start { await $0.goForWalk() } }

    /// `navaja://mascota?pelea=1`, o «¡Pelea!» en el menú.
    func startFight() { start { await $0.goFight() } }

    private func start(_ go: @escaping (MascotOutings) async -> Void) {
        guard canGoOut(), companion.line != nil else { return }
        cancel()
        outing = Task { [weak self] in
            guard let self else { return }
            await go(self)
            if !Task.isCancelled { schedule() }
        }
    }

    /// Se va al ala izquierda por detrás de la cámara y vuelve de izquierda
    /// a derecha con dos amigos al azar, que cruzan el notch entero.
    private func goForWalk() async {
        let friends = await others(2, from: companion.pool)
        guard !Task.isCancelled, canGoOut(), !stage.characters.isEmpty else { return }
        stage.openLeftWing()
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        let duration = walkDuration
        stage.characters.forEach { $0.walk(to: .left, duration: duration) }
        try? await Task.sleep(for: .seconds(duration + 0.7))
        guard !Task.isCancelled else { return }
        var total: TimeInterval = 0
        for view in stage.characters {
            total = max(total, view.lead(friends: friends, speed: Self.walkSpeed, friendHeight: 25))
        }
        try? await Task.sleep(for: .seconds(total + 0.3))
        guard !Task.isCancelled else { return }
        finish()
    }

    /// Se abre el ala izquierda, entra un rival de su grupo y se pelean. Gana tres de cada cuatro.
    private func goFight() async {
        let group = companion.line.map { CharacterCatalog.lines(in: $0.group) } ?? []
        guard let rival = await others(1, from: group.count > 1 ? group : companion.pool).first,
              !Task.isCancelled, canGoOut(), !stage.characters.isEmpty else { return }
        stage.openLeftWing()
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        let wins = Int.random(in: 0..<4) > 0
        await withTaskGroup(of: Void.self) { group in
            for view in stage.characters { group.addTask { await view.fight(rival: rival, wins: wins) } }
        }
        guard !Task.isCancelled else { return }
        finish()
        if wins { onWin() }
    }

    private func finish() {
        stage.closeLeftWing()
        if let line = companion.line { sprites.keep(only: line.forms) }
    }

    /// Otros personajes, en una forma cualquiera de la suya. Casi siempre de
    /// los ya descargados: uno nuevo de vez en cuando, no dos por paseo.
    private func others(_ count: Int, from lines: [CharacterLine]) async -> [CharacterSprite] {
        let forms = lines.filter { $0 != companion.line }.shuffled().compactMap { $0.forms.randomElement() }
        let ready = forms.filter(sprites.isOnDisk)
        let wanted = ready.count < 8 ? count : Int.random(in: 0..<4) == 0 ? 1 : 0
        let new = forms.filter { !ready.contains($0) }.prefix(wanted)
        var result: [CharacterSprite] = []
        for form in (new + ready).prefix(count).shuffled() {
            if let sprite = await sprites.sprite(for: form) { result.append(sprite) }
        }
        return result
    }

    private var walkDuration: TimeInterval {
        let distance = stage.characters.first.map { $0.bounds.width - NotchGeometry.mascotWing / 2 - NotchGeometry.walkWing / 2 - 8 } ?? 220
        return TimeInterval(distance / Self.walkSpeed)
    }
}
