import Foundation

/// Cuándo se apaga solo «mantener despierto», y antes lo de la tapa cerrada.
enum AwakeLimits {
    static let lowBatteryPercent = 15
    static let lidBatteryPercent = 20

    enum StopReason: Equatable {
        case unplugged
        case lowBattery(Int)
    }

    enum LidStopReason: Equatable {
        case heat
        case lowBattery(Int)
    }

    static func stopReason(whilePluggedIn: Bool, isPluggedIn: Bool, percent: Int?) -> StopReason? {
        guard !isPluggedIn else { return nil }
        if whilePluggedIn { return .unplugged }
        return percent.flatMap { $0 <= lowBatteryPercent ? .lowBattery($0) : nil }
    }

    /// Cerrado no se ventila igual: con calor o poca batería, que se duerma.
    static func lidStopReason(isClosed: Bool, heat: ProcessInfo.ThermalState, isPluggedIn: Bool, percent: Int?) -> LidStopReason? {
        if isClosed, heat == .serious || heat == .critical { return .heat }
        guard !isPluggedIn, let percent, percent <= lidBatteryPercent else { return nil }
        return .lowBattery(percent)
    }
}
