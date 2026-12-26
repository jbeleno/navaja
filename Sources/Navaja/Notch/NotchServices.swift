import Foundation

/// Lo que enseñan las pestañas del notch. Hay uno, compartido entre todas las pantallas.
@MainActor
struct NotchServices {
    let music: NowPlayingService
    let reminders: RemindersService
    let shelf: ShelfStore
    let mirror: MirrorCamera
    let keepAwake: KeepAwake
    let network: NetworkStatus
    let speed: SpeedTest
    let system: SystemMonitor
    let history: ClipboardHistory
    let mascot: MascotBrain
    let actions: NotchActions
    let activity: TabActivity

    init(history: ClipboardHistory, keepAwake: KeepAwake, actions: NotchActions,
         music: NowPlayingService = NowPlayingService(), reminders: RemindersService = RemindersService(), shelf: ShelfStore = ShelfStore(),
         mascot: MascotBrain? = nil) {
        self.music = music
        self.reminders = reminders
        self.shelf = shelf
        mirror = MirrorCamera()
        self.keepAwake = keepAwake
        network = NetworkStatus()
        speed = SpeedTest()
        system = SystemMonitor()
        self.history = history
        self.mascot = mascot ?? MascotBrain(senses: MascotSenses(music: music, keepAwake: keepAwake, history: history))
        self.actions = actions
        activity = TabActivity(music: music, reminders: reminders, mirror: mirror, power: keepAwake.power, network: network, system: system)
    }
}
