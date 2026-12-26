import AppKit

/// Las teclas de brillo del Mac también para el monitor externo: con el
/// ratón en el monitor, suben y bajan su brillo por DDC y el notch de esa
/// pantalla enseña el nivel. Con el ratón en la pantalla del Mac, macOS
/// las maneja como siempre.
///
/// Las teclas de brillo llegan como eventos de sistema (NX_SYSDEFINED,
/// subtipo 8), como las de música; leerlos y quedárselos pide el permiso
/// de Accesibilidad que Navaja ya usa.
@MainActor
final class ExternalBrightness {
    private var tap: CFMachPort?
    private var ddc: DisplayDDC?
    private let queue = DispatchQueue(label: "navaja.ddc")
    private var value: Int
    private static let defaultsKey = "monitor.brillo"
    /// 16 pasos, como el brillo de macOS.
    private static let step = 6

    private enum KeyCode {
        static let brightnessUp = 2
        static let brightnessDown = 3
    }

    init() {
        value = UserDefaults.standard.object(forKey: Self.defaultsKey) as? Int ?? 50
    }

    func start() {
        findDisplay()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.findDisplay() }
        }
        installTap()
        // Sin el permiso no hay tap. macOS avisa al darlo, un poco antes de que valga.
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.installTap() }
        }
    }

    /// Al conectar o quitar pantallas. Lo que dice el monitor al aparecer
    /// vale; después puede ir con retraso y manda el valor recordado.
    private func findDisplay() {
        queue.async { [weak self] in
            let ddc = DisplayDDC.external()
            let current = ddc?.brightness()
            DispatchQueue.main.async {
                guard let self else { return }
                if self.ddc == nil, let current, current <= 100 { self.value = current }
                self.ddc = ddc
            }
        }
    }

    private func installTap() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << 14) // NX_SYSDEFINED
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            let me = Unmanaged<ExternalBrightness>.fromOpaque(info).takeUnretainedValue()
            // El tap cuelga del run loop principal: el evento no cambia de hilo.
            nonisolated(unsafe) let current = event
            let isForMonitor = MainActor.assumeIsolated {
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = me.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return false
                }
                return me.handle(current)
            }
            return isForMonitor ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                          eventsOfInterest: mask, callback: callback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    /// Devuelve true si la tecla era para el monitor (y macOS no debe verla).
    private func handle(_ event: CGEvent) -> Bool {
        guard ddc != nil, isMouseOnExternalScreen,
              let system = NSEvent(cgEvent: event), system.type == .systemDefined, system.subtype.rawValue == 8 else { return false }
        let code = (system.data1 & 0xFFFF_0000) >> 16
        guard code == KeyCode.brightnessUp || code == KeyCode.brightnessDown else { return false }
        let isDown = (system.data1 & 0xFF00) >> 8 == 0x0A
        if isDown { change(by: code == KeyCode.brightnessUp ? Self.step : -Self.step) }
        return true
    }

    private var isMouseOnExternalScreen: Bool {
        guard let number = NSScreen.underMouse?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
        return CGDisplayIsBuiltin(number.uint32Value) == 0
    }

    private func change(by delta: Int) {
        value = max(0, min(100, value + delta))
        UserDefaults.standard.set(value, forKey: Self.defaultsKey)
        let target = value
        let ddc = ddc
        queue.async { ddc?.setBrightness(target) }
        let filled = Int((Double(value) / 10).rounded())
        let bar = String(repeating: "▰", count: filled) + String(repeating: "▱", count: 10 - filled)
        Toast.show("Monitor  \(bar)  \(value) %", kind: .brightness, spoken: "Brillo del monitor, \(value) %")
    }
}
