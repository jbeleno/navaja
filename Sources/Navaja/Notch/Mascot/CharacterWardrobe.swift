import AppKit

/// El dibujo que lleva puesto el personaje: lo carga, lo cambia y lo hace evolucionar.
@MainActor
final class CharacterWardrobe {
    private(set) var isEvolving = false
    private var worn: (sprite: CharacterSprite, form: SpriteID)?
    var form: SpriteID? { worn?.form }
    private var loading: Task<Void, Never>?
    private let companion: MascotCompanion
    private let stage: MascotStage
    private let sprites: SpriteStore
    private let firstRetry: Duration

    init(companion: MascotCompanion, stage: MascotStage, sprites: SpriteStore, firstRetry: Duration = .seconds(30)) {
        self.companion = companion
        self.stage = stage
        self.sprites = sprites
        self.firstRetry = firstRetry
    }

    /// Una vista recién puesta: el mismo dibujo que las demás.
    func dress(_ view: any MascotFace) {
        if let character = view as? CharacterLayerView, let worn { character.setSprite(worn.sprite, height: companion.height) }
    }

    /// Pone el dibujo del personaje de ahora.
    func load() {
        loading?.cancel()
        guard let line = companion.line, let form = companion.form else { return takeOff() }
        // Al acabar de cambiar de forma se vuelve a mirar quién toca.
        guard !isEvolving, form != worn?.form else { return }
        sprites.keep(only: line.forms)
        loading = Task { await load(form, of: line) }
    }

    private func load(_ form: SpriteID, of line: CharacterLine) async {
        var retry = firstRetry
        while !Task.isCancelled {
            let sprite = await sprites.sprite(for: form)
            guard !Task.isCancelled, companion.form == form else { return }
            if let sprite {
                wear(sprite, form)
                // Las siguientes formas, ya descargadas para cuando cambie.
                for next in line.forms where next != form { await sprites.prefetch(next) }
                return
            }
            if !stage.isCharacterMissing {
                Toast.show("No pude descargar a \(companion.name ?? "ese personaje")", kind: .warning)
                // Mejor la carita que el dibujo de otro con su nombre.
                takeOff()
                stage.isCharacterMissing = true
            }
            if sprites.isHopeless(form) { return }
            try? await Task.sleep(for: retry)
            retry = min(retry * 2, .seconds(15 * 60))
        }
    }

    private func wear(_ sprite: CharacterSprite, _ form: SpriteID) {
        // Si ya había uno, el nuevo aparece con destello; al arrancar, sin más.
        let isReplacing = worn != nil
        worn = (sprite, form)
        stage.isCharacterMissing = false
        stage.characters.forEach { isReplacing ? $0.appear(sprite, height: companion.height) : $0.setSprite(sprite, height: companion.height) }
    }

    private func takeOff() {
        worn = nil
        stage.isCharacterMissing = false
    }

    /// Cambia de forma en todas las pantallas; `finished` se llama siempre, salga como salga.
    func evolve(from: Int, to: Int, finished: @escaping () -> Void) {
        guard let line = companion.line else { return finished() }
        isEvolving = true
        Task {
            await evolve(line, from: from, to: to)
            isEvolving = false
            // Se puede elegir otro mientras cambia, o no haber podido descargar la forma nueva.
            if companion.form != worn?.form { load() }
            finished()
        }
    }

    private func evolve(_ line: CharacterLine, from: Int, to: Int) async {
        guard let next = await sprites.sprite(for: line.forms[to]), companion.line == line else { return }
        worn = (next, line.forms[to])
        stage.isCharacterMissing = false
        let height = companion.height
        let views = stage.characters
        guard !views.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            for view in views { group.addTask { await view.evolve(to: next, height: height) } }
        }
        Toast.show(line.evolutionText(from: from, to: to), kind: .evolved)
    }
}
