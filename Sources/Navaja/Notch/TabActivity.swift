import Foundation

/// Enciende lo que necesita la pestaña que se está viendo (cámara, medidas del
/// Mac y de la red, posición de la canción) y apaga lo demás.
///
/// Lo dice la ventana del notch y no cada vista: SwiftUI no avisa si reaparece
/// a mitad del cierre ni al quitar la ventana. Con dos pantallas puede haber
/// dos notch abiertos un momento, y cerrar uno no apaga lo del otro.
@MainActor
final class TabActivity {
    private let music: NowPlayingService
    private let reminders: RemindersService
    private let mirror: MirrorCamera
    private let power: PowerStatus
    private let network: NetworkStatus
    private let system: SystemMonitor
    private var shown: [ObjectIdentifier: NotchModel.Tab] = [:]

    init(music: NowPlayingService, reminders: RemindersService, mirror: MirrorCamera, power: PowerStatus, network: NetworkStatus, system: SystemMonitor) {
        self.music = music
        self.reminders = reminders
        self.mirror = mirror
        self.power = power
        self.network = network
        self.system = system
    }

    /// nil: ese notch está cerrado.
    func show(_ tab: NotchModel.Tab?, in notch: NotchModel) {
        let before = Set(shown.values)
        shown[ObjectIdentifier(notch)] = tab
        let now = Set(shown.values)
        before.subtracting(now).forEach(stop)
        now.subtracting(before).forEach(start)
    }

    private func start(_ tab: NotchModel.Tab) {
        switch tab {
        case .music: music.setWatched(true)
        case .reminders: reminders.refresh()
        case .mirror: mirror.start()
        case .energy: power.refresh()
        case .network: network.startSampling()
        case .system: system.start()
        case .shelf, .navaja: break
        }
    }

    private func stop(_ tab: NotchModel.Tab) {
        switch tab {
        case .music: music.setWatched(false)
        case .mirror: mirror.stop()
        case .network: network.stopSampling()
        case .system: system.stop()
        case .reminders, .energy, .shelf, .navaja: break
        }
    }
}
