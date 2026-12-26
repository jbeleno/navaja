import IOKit.ps

/// Lo que dice macOS de la batería en un momento dado.
struct PowerReading: Equatable {
    var isPluggedIn = true
    var isCharging = false
    /// nil en un Mac sin batería.
    var percent: Int?
    /// Minutos de batería que estima macOS; nil enchufado o mientras calcula.
    var minutesLeft: Int?

    static func system() -> PowerReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        var reading = PowerReading()
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            if let current = description[kIOPSCurrentCapacityKey] as? Int,
               let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0 {
                reading.percent = Int((Double(current) / Double(maximum) * 100).rounded())
            }
            reading.isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
            reading.isPluggedIn = description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
        }
        let estimate = IOPSGetTimeRemainingEstimate()
        if !reading.isPluggedIn, estimate > 0 { reading.minutesLeft = Int(estimate / 60) }
        return reading
    }
}
