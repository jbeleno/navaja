import AppKit
@testable import Navaja

extension NotchActions {
    static var none: NotchActions { NotchActions(captureArea: {}, captureScreen: {}, captureText: {}, openClipboard: {}, openVault: {}, pickColor: {}) }
}

extension UserDefaults {
    /// Preferencias en un fichero de `root`: con un nombre normal, cada prueba dejaría uno en `~/Library/Preferences`.
    static func temporary(in root: URL) -> UserDefaults {
        UserDefaults(suiteName: root.appendingPathComponent("ajustes").path)!
    }
}

extension NotchServices {
    /// Con todo en `root` y la carita de mascota: ni descargas ni nada en la carpeta de Navaja.
    @MainActor
    static func isolated(in root: URL, reminders: RemindersService) -> NotchServices {
        let history = ClipboardHistory(store: ClipStore(root: root), pasteboard: .withUniqueName())
        let keepAwake = KeepAwake(power: PowerStatus { PowerReading(isPluggedIn: false, percent: 64, minutesLeft: 190) })
        let music = NowPlayingService()
        let companion = MascotCompanion(defaults: .temporary(in: root))
        companion.choose(nil)
        let mascot = MascotBrain(senses: MascotSenses(music: music, keepAwake: keepAwake, history: history),
                                 companion: companion, sprites: SpriteStore(root: root) { _ in nil }, beatTap: nil)
        return NotchServices(history: history, keepAwake: keepAwake, actions: .none, music: music, reminders: reminders,
                             shelf: ShelfStore(storeURL: root.appendingPathComponent("estante.json")), mascot: mascot)
    }
}
