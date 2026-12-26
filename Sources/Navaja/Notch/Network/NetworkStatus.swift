import Foundation
import Network

/// La conexión de ahora: Wi-Fi, cable o datos del iPhone, cuánto se ha
/// gastado en ella y el tráfico de este momento.
/// macOS marca como «cara» (`isExpensive`) la conexión compartida desde el
/// iPhone: así se sabe que está tirando de datos móviles.
@MainActor
final class NetworkStatus: ObservableObject {
    enum Kind {
        case wifi, ethernet, phone, other, offline

        var title: String {
            switch self {
            case .wifi: "Wi-Fi"
            case .ethernet: "Cable"
            case .phone: "Datos del iPhone"
            case .other: "Conectado"
            case .offline: "Sin conexión"
            }
        }

        var symbol: String {
            switch self {
            case .wifi: "wifi"
            case .ethernet: "cable.connector"
            case .phone: "personalhotspot"
            case .other: "network"
            case .offline: "wifi.slash"
            }
        }
    }

    @Published private(set) var kind = Kind.offline
    @Published private(set) var isLowDataMode = false
    @Published private(set) var interfaceName: String?
    /// Gastado desde que Navaja vio empezar esta conexión.
    @Published private(set) var sessionBytes = InterfaceCounters.Bytes(received: 0, sent: 0)
    @Published private(set) var sessionStart = Date()
    /// Bytes por segundo en este momento.
    @Published private(set) var rate = InterfaceCounters.Bytes(received: 0, sent: 0)

    private let monitor = NWPathMonitor()
    private var baseline: InterfaceCounters.Bytes?
    private var lastSample: (bytes: InterfaceCounters.Bytes, at: Date)?
    private var timer: Timer?

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async { self?.apply(path) }
        }
        monitor.start(queue: DispatchQueue(label: "navaja.network"))
    }

    /// Mientras se ve la pestaña: el gasto se calcula contra los contadores
    /// del inicio de la conexión, así que no hace falta medir con ella cerrada.
    func startSampling() {
        guard timer == nil else { return }
        lastSample = nil
        sample()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
    }

    func stopSampling() {
        timer?.invalidate()
        timer = nil
    }

    var isUsingPhoneData: Bool { kind == .phone }

    /// Lo que lleva gastado la interfaz ahora mismo, para medir una prueba.
    func currentCounters() -> InterfaceCounters.Bytes? {
        interfaceName.flatMap(InterfaceCounters.read(interface:))
    }

    private func apply(_ path: NWPath) {
        let newInterface = path.availableInterfaces.first?.name
        let newKind: Kind
        if path.status != .satisfied {
            newKind = .offline
        } else if path.isExpensive {
            newKind = .phone
        } else if path.usesInterfaceType(.wifi) {
            newKind = .wifi
        } else if path.usesInterfaceType(.wiredEthernet) {
            newKind = .ethernet
        } else {
            newKind = .other
        }
        isLowDataMode = path.isConstrained
        // Conexión distinta: el gasto vuelve a empezar.
        if newInterface != interfaceName || newKind != kind {
            interfaceName = newInterface
            kind = newKind
            baseline = currentCounters()
            sessionStart = Date()
            sessionBytes = .init(received: 0, sent: 0)
            rate = .init(received: 0, sent: 0)
            lastSample = nil
        }
    }

    private func sample() {
        guard let now = currentCounters() else { return }
        if let baseline { sessionBytes = now - baseline }
        if let last = lastSample {
            let seconds = max(Date().timeIntervalSince(last.at), 0.5)
            let delta = now - last.bytes
            rate = .init(received: UInt64(Double(delta.received) / seconds), sent: UInt64(Double(delta.sent) / seconds))
        }
        lastSample = (now, Date())
    }

    /// «245 MB», «1,2 GB», «830 KB».
    static func format(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
