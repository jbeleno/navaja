import AppKit
import Combine

/// Mantener el Mac despierto (como Amphetamine o `caffeinate -d`): ni la
/// pantalla ni el Mac se duermen por inactividad mientras esté activo.
/// Usa una «aserción» de energía de macOS, la misma que pone un vídeo a
/// pantalla completa. Si Navaja se cierra, macOS la retira sola.
/// Cerrar la tapa lo duerme igual, salvo con el modo «tapa cerrada»
/// (`LidSleep`), que se activa aparte y con confirmación.
///
/// Viene apagado y nunca se enciende solo. Se apaga solo al acabar el
/// tiempo, al desenchufar (si se eligió «mientras esté enchufado») o si con
/// batería baja del 15 %. La tapa se suelta antes: al 20 % o si se calienta.
@MainActor
final class KeepAwake: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var endsAt: Date?
    @Published private(set) var mode: Duration?
    @Published private(set) var isLidMode = false
    /// Cómo fue la última vez que se cerró la tapa, para enseñarlo al volver.
    @Published private(set) var lidReport: String?

    let power: PowerStatus
    private var assertions = SleepAssertions()
    private var timer: Timer?
    private var subscriptions = Set<AnyCancellable>()
    private let lid = LidSleep()
    private var lidClosedAt: Date?
    private var sleptWhileClosed = false

    private let now: () -> Date

    init(power: PowerStatus, now: @escaping () -> Date = Date.init) {
        self.power = power
        self.now = now
        power.objectWillChange.sink { [weak self] _ in
            // objectWillChange llega antes del cambio: se mira en la siguiente vuelta.
            DispatchQueue.main.async { self?.checkPower() }
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .receive(on: DispatchQueue.main) // macOS lo manda desde otro hilo
            .sink { [weak self] _ in self?.checkLidLimits() }
            .store(in: &subscriptions)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.sleptWhileClosed = true }
        }.store(in: &subscriptions)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.stopWhenTimeIsUp() }
        }.store(in: &subscriptions)
        lid.onLidChange = { [weak self] closed in self?.lidChanged(closed: closed) }
    }

    func start(_ duration: Duration) {
        switch AwakeLimits.stopReason(whilePluggedIn: duration == .whilePluggedIn, isPluggedIn: power.isPluggedIn, percent: power.percent) {
        case .unplugged: return Toast.show("Ahora mismo no estás enchufado", kind: .warning)
        case let .lowBattery(percent): return Toast.show("Queda un \(percent) % de batería: enchúfalo para mantenerlo despierto", kind: .warning)
        case nil: break
        }
        releaseAssertions()
        guard assertions.hold() else {
            stop()
            return
        }
        isActive = true
        mode = duration
        lidReport = nil
        if let seconds = duration.seconds {
            endsAt = now().addingTimeInterval(seconds)
            stopWhenTimeIsUp()
        }
    }

    /// Los temporizadores no cuentan mientras el Mac duerme: al despertar se vuelve a mirar la hora.
    private func stopWhenTimeIsUp() {
        guard let endsAt else { return }
        let remaining = endsAt.timeIntervalSince(now())
        guard remaining > 0 else { return stop() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: remaining, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func stop() {
        endLidMode()
        releaseAssertions()
    }

    private func releaseAssertions() {
        timer?.invalidate()
        timer = nil
        assertions.release()
        isActive = false
        endsAt = nil
        mode = nil
    }

    // MARK: - Tapa cerrada

    /// Que siga despierto también con la tapa cerrada. Quien llame lo
    /// confirma antes. Si «mantener despierto» no estaba activo, se activa.
    func startLidMode() {
        guard !isLidMode else { return }
        // Con un monitor puede estar ya cerrada, y entonces también cuenta el calor.
        let isClosed = LidSleep.isClosed == true
        switch AwakeLimits.lidStopReason(isClosed: isClosed, heat: ProcessInfo.processInfo.thermalState,
                                         isPluggedIn: power.isPluggedIn, percent: power.percent) {
        case .heat: return Toast.show("El Mac está caliente: con la tapa cerrada es mejor que duerma", kind: .warning)
        case .lowBattery:
            return Toast.show("Con menos del \(AwakeLimits.lidBatteryPercent) % de batería no se puede con la tapa cerrada", kind: .warning)
        case nil: break
        }
        if !isActive { start(.untilOff) }
        guard isActive else { return }
        guard lid.begin() else {
            Toast.show("macOS no dejó cambiar lo de la tapa", kind: .warning)
            return
        }
        lidReport = nil
        isLidMode = true
        if isClosed {
            lidClosedAt = Date()
            sleptWhileClosed = false
        }
        Toast.show(isClosed ? "Sigue despierto con la tapa cerrada" : "Ya puedes cerrar la tapa: sigue despierto", kind: .awake)
    }

    func endLidMode() {
        guard isLidMode else { return }
        lid.end()
        isLidMode = false
        lidClosedAt = nil
    }

    private func lidChanged(closed: Bool) {
        if closed {
            lidClosedAt = Date()
            sleptWhileClosed = false
            lid.reassert()
            checkLidLimits()
            if isLidMode, !DisplaySleep.hasExternalScreen { DisplaySleep.now() }
        } else if let since = lidClosedAt {
            lidClosedAt = nil
            let minutes = max(Int(Date().timeIntervalSince(since) / 60), 1)
            lidReport = sleptWhileClosed
                ? "Ojo: macOS lo durmió con la tapa cerrada."
                : "Aguantó \(minutes) min con la tapa cerrada."
        }
    }

    private func checkLidLimits() {
        guard isLidMode, let reason = AwakeLimits.lidStopReason(
            isClosed: lidClosedAt != nil, heat: ProcessInfo.processInfo.thermalState,
            isPluggedIn: power.isPluggedIn, percent: power.percent
        ) else { return }
        endLidMode()
        switch reason {
        case .heat:
            lidReport = "Se calentó con la tapa cerrada y lo dejé dormir."
        case let .lowBattery(percent):
            lidReport = "Tapa cerrada se apagó al \(percent) % de batería."
            Toast.show("Batería al \(percent) %: cerrar la tapa ya lo duerme", kind: .power)
        }
    }

    /// Apaga la pantalla pero el Mac sigue despierto (descargas, migraciones…).
    /// Si «mantener despierto» no estaba activo, se activa sin límite.
    /// Con la pantalla dormida macOS apaga también la luz del teclado. Se
    /// vuelve con el ratón o una tecla (puede pedir la contraseña, según
    /// Ajustes → Pantalla bloqueada).
    func turnOffScreen() {
        if !isActive { start(.untilOff) }
        // Con poca batería no se activa, pero apagar la pantalla sigue valiendo.
        if isActive { Toast.show("La pantalla se apaga en 2 s · el Mac sigue despierto", kind: .awake) }
        // Margen para soltar el ratón: moverlo la volvería a encender.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { DisplaySleep.now() }
    }

    /// Activa sin límite o apaga, para un botón único.
    func toggle() {
        isActive ? stop() : start(.untilOff)
    }

    /// «quedan 42 min», «hasta desenchufar» o «sin límite».
    var remainingText: String {
        guard isActive else { return "" }
        if mode == .whilePluggedIn { return "hasta desenchufar" }
        guard let endsAt else { return "sin límite" }
        let minutes = max(Int((endsAt.timeIntervalSince(now()) / 60).rounded(.up)), 0)
        return minutes >= 60 ? "quedan \(minutes / 60) h \(minutes % 60) min" : "quedan \(minutes) min"
    }

    private func checkPower() {
        guard isActive else { return }
        lid.reassert()
        checkLidLimits()
        guard let reason = AwakeLimits.stopReason(
            whilePluggedIn: mode == .whilePluggedIn, isPluggedIn: power.isPluggedIn, percent: power.percent
        ) else { return }
        stop()
        switch reason {
        case .unplugged: Toast.show("Desenchufado: el Mac ya puede dormirse", kind: .power)
        case let .lowBattery(percent): Toast.show("Batería al \(percent) %: apago «mantener despierto»", kind: .power)
        }
    }
}
