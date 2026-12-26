@preconcurrency import AVFoundation

/// La cámara del espejo. Solo funciona mientras la pestaña está a la vista:
/// `TabActivity` la enciende al verla y la apaga al cambiar de pestaña o cerrar
/// el notch. Mientras está encendida, macOS enseña su luz verde, como con
/// cualquier app.
@MainActor
final class MirrorCamera: ObservableObject {
    enum Access {
        case unknown, granted, denied, noCamera
    }

    @Published private(set) var access = Access.unknown
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "navaja.mirror")
    private var configured = false
    /// Si la pestaña está a la vista. Se puede dar el permiso con ella ya cerrada.
    private(set) var isWanted = false

    init() {
        refreshAccess()
    }

    func refreshAccess() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: access = AVCaptureDevice.default(for: .video) == nil ? .noCamera : .granted
        case .denied, .restricted: access = .denied
        default: access = .unknown
        }
    }

    func requestAccess() {
        Task {
            _ = await AVCaptureDevice.requestAccess(for: .video)
            isWanted ? start() : refreshAccess()
        }
    }

    func start() {
        isWanted = true
        refreshAccess()
        guard access == .granted else { return }
        if !configured { configure() }
        let session = session
        queue.async { if !session.isRunning { session.startRunning() } }
    }

    func stop() {
        isWanted = false
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            access = .noCamera
            return
        }
        session.beginConfiguration()
        // Calidad media: para mirarse sobra y gasta menos.
        session.sessionPreset = .medium
        if session.canAddInput(input) { session.addInput(input) }
        session.commitConfiguration()
        configured = true
    }
}
