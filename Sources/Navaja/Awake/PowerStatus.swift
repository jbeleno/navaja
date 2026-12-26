import Foundation

/// Enchufado o con batería, el porcentaje y cuánto le queda según macOS.
/// macOS avisa cada vez que cambia la fuente de energía; además se
/// relee cada minuto porque la estimación de tiempo va cambiando.
@MainActor
final class PowerStatus: ObservableObject {
    @Published private(set) var reading = PowerReading()
    var isPluggedIn: Bool { reading.isPluggedIn }
    var isCharging: Bool { reading.isCharging }
    var percent: Int? { reading.percent }
    var minutesLeft: Int? { reading.minutesLeft }

    private let read: () -> PowerReading?
    private var watch: PowerSourceWatch?
    private var timer: Timer?

    init(read: @escaping () -> PowerReading? = PowerReading.system) {
        self.read = read
        refresh()
        watch = PowerSourceWatch { [weak self] in self?.refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer?.tolerance = 10
    }

    /// Asignar avisa aunque el valor sea el mismo, y cada aviso repinta el notch.
    func refresh() {
        if let new = read(), new != reading { reading = new }
    }

    /// «Enchufado · 85 % cargando» o «Con batería · 64 % · unas 3 h 10 min».
    var summary: String {
        guard let percent else { return "Enchufado" }
        if isPluggedIn {
            return "Enchufado · \(percent) %" + (isCharging ? " cargando" : "")
        }
        guard let minutesLeft else { return "Con batería · \(percent) % · calculando cuánto queda…" }
        let time = minutesLeft >= 60 ? "\(minutesLeft / 60) h \(minutesLeft % 60) min" : "\(minutesLeft) min"
        return "Con batería · \(percent) % · unas \(time)"
    }

    var symbol: String {
        if isPluggedIn { return isCharging ? "battery.100percent.bolt" : "powerplug.fill" }
        switch percent ?? 100 {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}
