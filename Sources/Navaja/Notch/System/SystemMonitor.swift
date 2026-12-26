import Foundation

/// El estado del Mac para la pestaña «Mac». Solo mide mientras la pestaña
/// está a la vista (cada 2 s); con el notch cerrado no gasta nada.
@MainActor
final class SystemMonitor: ObservableObject {
    /// Uso de CPU de 0 a 1, todos los núcleos juntos.
    @Published private(set) var cpu: Double?
    /// Los últimos 2 minutos de CPU, para la gráfica.
    @Published private(set) var cpuHistory: [Double] = []
    @Published private(set) var memory: SystemSensors.Memory?
    @Published private(set) var temperature = TemperatureReader.Reading()
    @Published private(set) var thermalState = ProcessInfo.ThermalState.nominal
    @Published private(set) var topApps: [AppCPUUsage.Entry] = []
    @Published private(set) var disk: SystemSensors.Disk?
    let bootDate = SystemSensors.bootDate

    static let interval: TimeInterval = 2
    static let historyLength = 60

    private let probe = SystemProbe()
    private var sampling: Task<Void, Never>?

    var isRunning: Bool { sampling != nil }

    func start() {
        guard sampling == nil else { return }
        // Al volver a la pestaña se empieza de cero: un hueco en la gráfica
        // mentiría sobre lo que pasó mientras no se miraba.
        cpuHistory = []
        cpu = nil
        sampling = Task { [weak self, probe] in
            await probe.reset()
            while true {
                let sample = await probe.sample()
                guard !Task.isCancelled, self?.show(sample) != nil else { return }
                try? await Task.sleep(for: .seconds(Self.interval))
            }
        }
    }

    func stop() {
        sampling?.cancel()
        sampling = nil
    }

    private func show(_ sample: SystemProbe.Sample) {
        if let usage = sample.cpu {
            cpu = usage
            cpuHistory = Array((cpuHistory + [usage]).suffix(Self.historyLength))
        }
        memory = sample.memory
        temperature = sample.temperature
        thermalState = ProcessInfo.processInfo.thermalState
        topApps = sample.topApps
        disk = sample.disk
    }
}
