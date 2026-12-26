import Foundation

/// Toma las medidas de la pestaña «Mac». Cada una tarda ~50 ms (casi todo,
/// los sensores): aquí no paran las animaciones del hilo principal.
actor SystemProbe {
    struct Sample: Sendable {
        /// De 0 a 1. nil en la primera medida: el uso es la diferencia entre dos.
        let cpu: Double?
        let memory: SystemSensors.Memory?
        let temperature: TemperatureReader.Reading
        let topApps: [AppCPUUsage.Entry]
        let disk: SystemSensors.Disk?
    }

    private lazy var temperatures = TemperatureReader()
    private let apps = AppCPUUsage()
    private var previousTicks: SystemSensors.CPUTicks?

    /// Olvida la medida anterior.
    func reset() {
        previousTicks = nil
        apps.reset()
    }

    func sample() -> Sample {
        let ticks = SystemSensors.cpuTicks()
        let cpu = previousTicks.flatMap { ticks?.usage(since: $0) }
        if let ticks { previousTicks = ticks }
        return Sample(cpu: cpu, memory: SystemSensors.memory(), temperature: temperatures.read(),
                      topApps: apps.top(3), disk: SystemSensors.disk())
    }
}
