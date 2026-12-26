import Foundation

/// Lo que la mascota hace sola según su estado: parpadear, sorber el café,
/// roncar o bailar al ritmo de lo que suena.
@MainActor
final class MascotHabits {
    var mood = MascotMood.happy {
        didSet { if mood != oldValue { schedule() } }
    }
    /// Con una reacción en la cara no baila.
    var isReacting = false

    private let stage: MascotStage
    private let beatTap: BeatTap?
    private var isRunning = false
    private var lastBeat = Date.distantPast
    private var blinkTimer: Timer?
    private var moodTimer: Timer?

    /// Sin `beatTap` no escucha el audio y baila a ritmo fijo.
    init(stage: MascotStage, beatTap: BeatTap?) {
        self.stage = stage
        self.beatTap = beatTap
        beatTap?.onBeat = { [weak self] strength in self?.beat(strength) }
    }

    func start() {
        isRunning = true
        schedule()
    }

    func stop() {
        isRunning = false
        schedule()
    }

    /// También al poner otra vista: solo la carita parpadea.
    func schedule() {
        [blinkTimer, moodTimer].forEach { $0?.invalidate() }
        blinkTimer = nil
        moodTimer = nil
        if isRunning, mood == .dancing, !Motion.isReduced() { beatTap?.start() } else { beatTap?.stop() }
        guard isRunning else { return }
        scheduleBlink()
        scheduleMood()
    }

    private func scheduleMood() {
        switch mood {
        case .coffee: moodTimer = .onMain(every: 9) { [weak self] in self?.stage.each { $0.sip() } }
        case .sleeping: moodTimer = .onMain(every: 2.4) { [weak self] in self?.stage.each { $0.snore() } }
        case .dancing: moodTimer = .onMain(every: 0.5) { [weak self] in self?.danceWithoutHearing() }
        default: break
        }
    }

    /// Cada 2,5–6 s, a veces dos seguidos, como la gente.
    private func scheduleBlink() {
        guard mood != .sleeping, stage.hasBlinkingFace else { return }
        blinkTimer = .onMain(after: .random(in: 2.5...6), tolerance: 0.5) { [weak self] in
            guard let self else { return }
            stage.each { $0.blink() }
            if Int.random(in: 0..<5) == 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.stage.each { $0.blink() } }
            }
            scheduleBlink()
        }
    }

    private func beat(_ strength: Double) {
        guard mood == .dancing, !isReacting, !Motion.isReduced() else { return }
        lastBeat = Date()
        stage.each { $0.beat(strength) }
    }

    /// Si el detector no oye nada (sin permiso, por ejemplo), a 120 golpes por minuto.
    private func danceWithoutHearing() {
        guard !isReacting, !Motion.isReduced(), Date().timeIntervalSince(lastBeat) > 1.2 else { return }
        stage.each { $0.beat(0.25) }
    }
}
