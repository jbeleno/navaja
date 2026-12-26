import AppKit
import Combine

/// Lo que la mascota nota de Navaja y del Mac: la música, el café de
/// «mantener despierto», la batería, el calor y si llevas un rato sin tocar nada.
@MainActor
final class MascotSenses {
    private(set) var conditions = MascotConditions() {
        didSet { if conditions != oldValue { onChange?(conditions) } }
    }
    var onChange: ((MascotConditions) -> Void)?
    /// Algo que da experiencia, y cuánta: copiar, una canción nueva, usar el Mac.
    var onActivity: ((Int) -> Void)?

    private let idleSeconds: () -> TimeInterval
    private var activeChecks = 0
    private var idleTimer: Timer?
    private var subscriptions = Set<AnyCancellable>()

    private static let sleepAfter: TimeInterval = 240

    init(music: NowPlayingService, keepAwake: KeepAwake, history: ClipboardHistory,
         idleSeconds: @escaping () -> TimeInterval = MascotSenses.systemIdleSeconds) {
        self.idleSeconds = idleSeconds
        music.$track.map { $0?.isPlaying == true }.removeDuplicates().sink { [weak self] playing in
            MainActor.assumeIsolated { self?.conditions.isMusicPlaying = playing }
        }.store(in: &subscriptions)
        music.$track.compactMap { $0?.isPlaying == true ? $0?.key : nil }.removeDuplicates().dropFirst().sink { [weak self] _ in
            MainActor.assumeIsolated { self?.onActivity?(4) }
        }.store(in: &subscriptions)
        history.$items.map { $0.first?.id }.removeDuplicates().dropFirst().sink { [weak self] _ in
            MainActor.assumeIsolated { self?.onActivity?(1) }
        }.store(in: &subscriptions)
        keepAwake.$isActive.removeDuplicates().sink { [weak self] active in
            MainActor.assumeIsolated { self?.conditions.isKeptAwake = active }
        }.store(in: &subscriptions)
        keepAwake.power.$reading.sink { [weak self] power in
            MainActor.assumeIsolated { self?.conditions.isTired = !power.isPluggedIn && (power.percent ?? 100) <= AwakeLimits.lowBatteryPercent }
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .receive(on: DispatchQueue.main) // macOS lo manda desde otro hilo
            .sink { [weak self] _ in self?.thermalChanged() }
            .store(in: &subscriptions)
        thermalChanged()
    }

    /// Empieza a mirar, cada 30 s, si sigues usando el Mac.
    func start() {
        idleTimer?.invalidate()
        idleTimer = .onMain(every: 30) { [weak self] in self?.checkIdle() }
    }

    func stop() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    func wake() { conditions.isAsleep = false }

    /// Con 4 min sin tocar nada se duerme; usando el Mac, un punto de
    /// experiencia por minuto.
    func checkIdle() {
        let idle = idleSeconds()
        if idle < 60 {
            activeChecks += 1
            if activeChecks.isMultiple(of: 2) { onActivity?(1) }
        }
        if !conditions.isAsleep, !conditions.isMusicPlaying, idle > Self.sleepAfter {
            conditions.isAsleep = true
        } else if conditions.isAsleep, idle < 30 {
            wake()
        }
    }

    private func thermalChanged() {
        let state = ProcessInfo.processInfo.thermalState
        conditions.isHot = state == .serious || state == .critical
    }

    nonisolated static func systemIdleSeconds() -> TimeInterval {
        min(CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved),
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown))
    }
}
