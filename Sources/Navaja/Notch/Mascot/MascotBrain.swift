import AppKit
import Combine

/// Decide qué hace la mascota y se lo dice a sus vistas (una por pantalla).
///
/// `MascotSenses` nota lo que pasa y de ahí sale su estado (`MascotConditions`).
/// Encima reacciona un momento a los avisos (copiar, guardar, una caída de
/// producción…), al ratón y a los clics. Lo que hace sola va aparte: las
/// costumbres de cada estado en `MascotHabits`, los paseos y las peleas en
/// `MascotOutings`, su dibujo en `CharacterWardrobe` y el cambio de cada hora
/// en `HourlyRotation`.
///
/// Con la pantalla apagada o el notch desactivado, todo se para.
@MainActor
final class MascotBrain {
    let companion: MascotCompanion
    let stage = MascotStage()
    private(set) var mood = MascotMood.happy

    private let senses: MascotSenses
    private let habits: MascotHabits
    private let outings: MascotOutings
    private let wardrobe: CharacterWardrobe
    private let rotation: HourlyRotation

    private var reaction: MascotReaction? {
        didSet { habits.isReacting = reaction != nil }
    }
    private var reactionEnd: Task<Void, Never>?
    private var isHovered = false
    private var lastPokeXP = Date.distantPast
    private var screensAsleep = false
    private var notchHidden = false
    private var isPaused: Bool { screensAsleep || notchHidden }
    private var subscriptions = Set<AnyCancellable>()

    init(senses: MascotSenses, companion: MascotCompanion = MascotCompanion(),
         sprites: SpriteStore = SpriteStore(), beatTap: BeatTap? = BeatTap()) {
        self.senses = senses
        self.companion = companion
        habits = MascotHabits(stage: stage, beatTap: beatTap)
        outings = MascotOutings(companion: companion, stage: stage, sprites: sprites)
        wardrobe = CharacterWardrobe(companion: companion, stage: stage, sprites: sprites)
        rotation = HourlyRotation(companion: companion)
        connect()
        observe()
        conditionsChanged(senses.conditions)
        pauseChanged()
    }

    func register(_ view: any MascotFace) {
        stage.add(view)
        view.onPoke = { [weak self] in self?.poke() }
        view.onMenu = { [weak self] event, view in
            guard let self else { return }
            NSMenu.popUpContextMenu(menu(), with: event, for: view)
        }
        view.show(mood: mood, reaction: reaction, animated: false)
        wardrobe.dress(view)
        habits.schedule()
    }

    // MARK: - Conexiones

    private func connect() {
        senses.onChange = { [weak self] in self?.conditionsChanged($0) }
        senses.onActivity = { [weak self] in self?.gain($0) }
        outings.canGoOut = { [weak self] in
            guard let self else { return false }
            return !senses.conditions.isMusicPlaying && !wardrobe.isEvolving && !isPaused
        }
        outings.isIdle = { [weak self] in
            guard let self else { return false }
            return (mood == .happy || mood == .coffee) && reaction == nil && !wardrobe.isEvolving
        }
        outings.onWin = { [weak self] in self?.gain(5) }
        rotation.onChange = { [weak self] in self?.rotated($0) }
    }

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.publisher(for: NSWorkspace.screensDidSleepNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.setScreensAsleep(true) }
        }.store(in: &subscriptions)
        workspace.publisher(for: NSWorkspace.screensDidWakeNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.setScreensAsleep(false) }
        }.store(in: &subscriptions)
        workspace.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.motionChanged() }
        }.store(in: &subscriptions)
        companion.$line.removeDuplicates().sink { [weak self] _ in
            DispatchQueue.main.async { self?.wardrobe.load() }
        }.store(in: &subscriptions)
        companion.$rotates.removeDuplicates().dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.wardrobe.load()
                self?.scheduleRotation()
            }
        }.store(in: &subscriptions)
        companion.$walks.dropFirst().merge(with: companion.$fights.dropFirst()).sink { [weak self] _ in
            DispatchQueue.main.async { self?.restartOutings() }
        }.store(in: &subscriptions)
    }

    // MARK: - Estado

    private func conditionsChanged(_ conditions: MascotConditions) {
        // La música corta lo que estuviera haciendo: vuelve a su sitio y baila.
        if conditions.isMusicPlaying, mood != .dancing { restartOutings() }
        let woke = mood == .sleeping && !conditions.isAsleep
        let next = conditions.mood
        if next != mood {
            if mood == .dancing { stage.each { $0.straighten() } }
            mood = next
            habits.mood = next
            render()
        }
        if woke, reaction == nil { react(.yawn) }
    }

    private func render() {
        stage.each { $0.show(mood: mood, reaction: reaction, animated: true) }
    }

    private func setScreensAsleep(_ asleep: Bool) {
        screensAsleep = asleep
        pauseChanged()
    }

    /// Con el notch desactivado nadie la ve.
    func setNotchHidden(_ hidden: Bool) {
        guard hidden != notchHidden else { return }
        notchHidden = hidden
        pauseChanged()
    }

    private func pauseChanged() {
        if isPaused {
            senses.stop()
            habits.stop()
            rotation.stop()
            outings.cancel()
        } else {
            senses.start()
            habits.start()
            outings.schedule()
            rotation.schedule()
        }
    }

    /// «Reducir movimiento» se puede cambiar con Navaja abierta.
    private func motionChanged() {
        stage.characters.forEach { if !$0.isBusy { $0.runIdle() } }
        habits.schedule()
        restartOutings()
    }

    private func scheduleRotation() {
        if !isPaused, !wardrobe.isEvolving { rotation.schedule() }
    }

    private func restartOutings() {
        outings.cancel()
        if !isPaused, !wardrobe.isEvolving { outings.schedule() }
    }

    // MARK: - Reacciones

    /// Un aviso de Navaja («Copiado», una caída…).
    func react(to kind: Toast.Kind) {
        switch kind {
        case .awake: if !Motion.isReduced() { stage.each { $0.hop(height: 3) } }
        case .saved: gain(3)
        case .done: gain(1)
        default: break
        }
        if let reaction = MascotReaction(kind) { react(reaction) }
    }

    func react(_ next: MascotReaction) {
        reaction = next
        if next != .yawn { senses.wake() }
        render()
        if !Motion.isReduced() { stage.each { next.move($0) } }
        reactionEnd?.cancel()
        reactionEnd = Task {
            try? await Task.sleep(for: .seconds(next.duration))
            guard !Task.isCancelled else { return }
            reaction = nil
            render()
        }
    }

    /// Cada movimiento del ratón (ya lo vigila el notch): despierta y se gira hacia él.
    func mouseMoved(to point: NSPoint) {
        senses.wake()
        let hovering = stage.follow(point)
        if hovering, !isHovered { react(.hello) }
        isHovered = hovering
    }

    private func poke() {
        react(.giggle)
        // Las caricias dan experiencia, pero como mucho una cada 10 s.
        if Date().timeIntervalSince(lastPokeXP) > 10 {
            lastPokeXP = Date()
            gain(1)
        }
    }

    // MARK: - Experiencia y evolución

    /// Para probar: experiencia de golpe (`navaja://mascota?xp=500`).
    func addExperience(_ amount: Int) { gain(amount) }

    private func gain(_ amount: Int) {
        guard !wardrobe.isEvolving, let event = companion.gain(amount) else { return }
        switch event {
        case let .levelUp(level): stage.characters.forEach { $0.levelUp(level) }
        case let .evolved(from, to): evolve(from: from, to: to)
        }
    }

    private func evolve(from: Int, to: Int) {
        outings.cancel()
        wardrobe.evolve(from: from, to: to) { [weak self] in
            self?.restartOutings()
            self?.scheduleRotation()
        }
    }

    private func rotated(_ change: MascotCompanion.RotationChange) {
        switch change {
        case .newCharacter:
            restartOutings()
            if let name = companion.name { Toast.show("¡Apareció \(name)!", kind: .evolved) }
        case let .evolved(from, to):
            evolve(from: from, to: to)
        }
    }

    // MARK: - Menú (clic derecho sobre la mascota, o el menú de Navaja)

    func startParade() { goOut(outings.startParade) }
    func startFight() { goOut(outings.startFight) }

    /// Pedido a mano: si ahora no puede, lo dice.
    private func goOut(_ go: () -> Void) {
        let excuse: String? = if companion.line == nil {
            "La carita no sale de paseo: elige un personaje"
        } else if stage.isCharacterMissing {
            "Aún no he podido descargar a \(companion.name ?? "ese personaje")"
        } else if Motion.isReduced() {
            "Con «Reducir movimiento» no pasea ni pelea"
        } else if senses.conditions.isMusicPlaying {
            "Está bailando: cuando pare la música"
        } else {
            nil
        }
        if let excuse { Toast.show(excuse, kind: .warning) } else { go() }
    }

    func menu() -> NSMenu {
        MascotMenu.build(companion: companion, actions: .init(
            choose: { [weak self] in self?.choose($0) },
            search: { [weak self] in Task { if let found = await CharacterPicker.search() { self?.choose(found.line, stage: found.stage) } } },
            addGif: { [weak self] in Task { if let line = await CharacterPicker.addGif() { self?.choose(line) } } },
            fight: { [weak self] in self?.startFight() },
            parade: { [weak self] in self?.startParade() },
            groupsChanged: { [weak self] in self?.scheduleRotation() }))
    }

    private func choose(_ line: CharacterLine?, stage: Int = 0) {
        companion.choose(line, stage: stage)
        // Otra forma del mismo no cambia `line`.
        wardrobe.load()
        restartOutings()
        if let name = companion.name { Toast.show("Ahora te acompaña \(name)", kind: .evolved) }
    }
}
