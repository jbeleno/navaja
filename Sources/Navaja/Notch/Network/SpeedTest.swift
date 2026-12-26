import Foundation

/// Prueba de velocidad con `networkQuality`, el medidor que trae macOS
/// (servidores de Apple). Solo corre cuando se pide; se corta a los 20 s
/// para que no gaste de más. Guarda solo el último resultado: es para saber
/// cómo está la conexión ahora, no para comparar.
@MainActor
final class SpeedTest: ObservableObject {
    struct Result {
        let downloadMbps: Double
        let uploadMbps: Double
        /// Viajes de ida y vuelta por minuto con la red ocupada: más es mejor.
        let responsivenessRPM: Double?
        let idleLatencyMs: Double?
        let dataUsed: UInt64?
        let date: Date

        /// Escala de Apple: menos de 300 RPM baja, 300–1000 media, más alta.
        var responsivenessLabel: String? {
            guard let rpm = responsivenessRPM else { return nil }
            return rpm < 300 ? "Mala" : rpm < 1000 ? "Normal" : "Buena"
        }
    }

    enum State {
        case idle
        case running(startedAt: Date)
        case done(Result)
        case failed(String)
    }

    @Published private(set) var state = State.idle
    /// Con datos del iPhone, antes de medir se pregunta.
    @Published private(set) var isConfirmingPhoneData = false
    private var process: Process?
    private static let maxSeconds = 20
    private let tool: URL

    init(tool: URL = URL(fileURLWithPath: "/usr/bin/networkQuality")) {
        self.tool = tool
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    /// Lo que hace el botón: con datos del iPhone, la primera vez avisa y la segunda mide.
    func ask(network: NetworkStatus, usingPhoneData: Bool) {
        if usingPhoneData, !isConfirmingPhoneData {
            isConfirmingPhoneData = true
        } else {
            run(network: network)
        }
    }

    func run(network: NetworkStatus) {
        guard !isRunning else { return }
        isConfirmingPhoneData = false
        let before = network.currentCounters()
        let process = Process()
        process.executableURL = tool
        process.arguments = ["-c", "-M", "\(Self.maxSeconds)"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            state = .failed("No se pudo lanzar networkQuality")
            return
        }
        self.process = process
        state = .running(startedAt: Date())
        // Se lee mientras corre: con la tubería llena se quedaría esperando y no acabaría.
        DispatchQueue.global(qos: .userInitiated).async {
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let status = process.terminationStatus
            let cancelled = process.terminationReason == .uncaughtSignal
            DispatchQueue.main.async {
                let after = network.currentCounters()
                let used = before.flatMap { b in after.map { ($0 - b).total } }
                self.finish(data: data, status: status, cancelled: cancelled, used: used)
            }
        }
    }

    func cancel() {
        isConfirmingPhoneData = false
        process?.terminate()
    }

    private func finish(data: Data, status: Int32, cancelled: Bool, used: UInt64?) {
        process = nil
        if cancelled {
            state = .idle
            return
        }
        let result = status == 0 ? Result(json: data, dataUsed: used) : nil
        state = result.map(State.done) ?? .failed("La prueba no terminó. ¿Hay conexión?")
    }
}

extension SpeedTest.Result {
    /// Lo que escribe `networkQuality -c`; nil si no es eso.
    init?(json data: Data, dataUsed: UInt64?) {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let download = json["dl_throughput"] as? Double else { return nil }
        self.init(
            downloadMbps: download / 1_000_000,
            uploadMbps: (json["ul_throughput"] as? Double ?? 0) / 1_000_000,
            responsivenessRPM: json["responsiveness"] as? Double ?? json["dl_responsiveness"] as? Double,
            idleLatencyMs: json["base_rtt"] as? Double,
            dataUsed: dataUsed,
            date: Date()
        )
    }
}
