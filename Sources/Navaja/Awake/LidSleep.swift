import Foundation
import IOKit
import IOKit.pwr_mgt

/// Que el Mac no se duerma al cerrar la tapa. Las aserciones de energía no
/// llegan a eso; lo decide el núcleo, con la misma orden que usa Amphetamine
/// (`kPMSetClamshellSleepState`), sin contraseña de administrador.
///
/// El núcleo no la retira si Navaja se cierra de golpe. Por eso, mientras
/// está activa, un proceso hijo (`LidGuard`) espera dormido y la retira él.
@MainActor
final class LidSleep {
    /// La tapa se acaba de cerrar (true) o de abrir (false).
    var onLidChange: ((Bool) -> Void)?

    private var notifications: IONotificationPortRef?
    private var notifier: io_object_t = 0
    private var guardInput: Pipe?
    private var wasClosed = false

    /// nil en un Mac sin tapa.
    static var isClosed: Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, nil, 0)?.takeRetainedValue() as? Bool
    }

    func begin() -> Bool {
        guard guardInput == nil else { return true }
        guard startGuard() else { return false }
        guard Self.setPrevented(true) else {
            end()
            return false
        }
        wasClosed = Self.isClosed ?? false
        observeLid()
        return true
    }

    /// macOS puede retirarla por su cuenta al cambiar de fuente de energía.
    func reassert() {
        if guardInput != nil { _ = Self.setPrevented(true) }
    }

    func end() {
        guard let guardInput else { return }
        _ = Self.setPrevented(false)
        // Un byte antes de cerrar: «ya está retirada, no toques nada».
        try? guardInput.fileHandleForWriting.write(contentsOf: Data([1]))
        try? guardInput.fileHandleForWriting.close()
        self.guardInput = nil
        if notifier != 0 { IOObjectRelease(notifier) }
        notifier = 0
        if let notifications { IONotificationPortDestroy(notifications) }
        notifications = nil
    }

    nonisolated static func setPrevented(_ prevented: Bool) -> Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(root, mach_task_self_, 0, &connection) == kIOReturnSuccess else { return false }
        defer { IOServiceClose(connection) }
        var input: UInt64 = prevented ? 1 : 0
        var outputCount: UInt32 = 0
        return IOConnectCallScalarMethod(connection, UInt32(kPMSetClamshellSleepState), &input, 1, nil, &outputCount) == kIOReturnSuccess
    }

    private func startGuard() -> Bool {
        guard let executable = Bundle.main.executableURL else { return false }
        let pipe = Pipe()
        // Sin esto, un guardián muerto tumbaría Navaja al escribirle.
        _ = fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        let process = Process()
        process.executableURL = executable
        process.arguments = [LidGuard.argument]
        process.standardInput = pipe
        guard (try? process.run()) != nil else { return false }
        guardInput = pipe
        return true
    }

    private func observeLid() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifications = port
        IONotificationPortSetDispatchQueue(port, .main)
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        IOServiceAddInterestNotification(port, root, kIOGeneralInterest, { context, _, _, _ in
            guard let context else { return }
            let lid = Unmanaged<LidSleep>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { lid.checkLid() }
        }, Unmanaged.passUnretained(self).toOpaque(), &notifier)
    }

    private func checkLid() {
        guard let closed = Self.isClosed, closed != wasClosed else { return }
        wasClosed = closed
        onLidChange?(closed)
    }
}

/// El proceso hijo: Navaja con otro argumento, sin ventanas, parado en una
/// lectura. Si la tubería se cierra sin el byte de despedida, Navaja murió:
/// el Mac vuelve a dormirse al cerrar la tapa.
enum LidGuard {
    static let argument = "--vigila-tapa"

    static func run() {
        let goodbye = FileHandle.standardInput.readData(ofLength: 1)
        if goodbye.isEmpty { _ = LidSleep.setPrevented(false) }
    }
}
