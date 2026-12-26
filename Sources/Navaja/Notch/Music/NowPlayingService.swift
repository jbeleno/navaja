import AppKit

/// Qué suena en Spotify o Música y sus controles.
///
/// Spotify y Música anuncian cada play, pausa y cambio de canción con una
/// notificación distribuida (`com.spotify.client.PlaybackStateChanged`,
/// `com.apple.Music.playerInfo`): así no hay que preguntarles nada mientras
/// no pase nada. AppleScript queda para lo que esas notificaciones no traen
/// (la carátula de Spotify, el estado de Música) y para los controles.
/// Con la canción sonando, la posición se calcula con el reloj; una consulta
/// cada 15 s la corrige si saltas a otro punto de la canción. Eso solo con la
/// pestaña a la vista: cerrada, una cada 2 min por si se pierde un aviso.
///
/// Alcove y Boring Notch usan la API privada MediaRemote, que Apple ha ido
/// cerrando desde macOS 15.4; esto solo cubre Spotify y Música, pero es la
/// vía oficial. La primera vez macOS pide permiso («Navaja quiere controlar Spotify»).
@MainActor
final class NowPlayingService: ObservableObject {
    struct Track: Equatable {
        var player: Player
        var isPlaying: Bool
        var title: String
        var artist: String
        var album: String
        var artworkURL: URL?
        /// Segundos, leídos en `positionDate`.
        var position: Double
        var duration: Double
        var positionDate = Date()

        var key: String { "\(player.rawValue)|\(title)|\(album)" }

        /// Dónde va la canción en `date`, sin preguntar al reproductor.
        func position(at date: Date) -> Double {
            guard isPlaying else { return position }
            return min(position + date.timeIntervalSince(positionDate), duration)
        }
    }

    /// El valor es el nombre que entiende AppleScript.
    enum Player: String, CaseIterable {
        case spotify = "Spotify"
        case music = "Music"

        var name: String { self == .spotify ? "Spotify" : "Música" }

        var bundleID: String {
            switch self {
            case .spotify: "com.spotify.client"
            case .music: "com.apple.Music"
            }
        }

        private var appURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }

        static var installed: [Player] { allCases.filter { $0.appURL != nil } }

        func open() {
            if let appURL { NSWorkspace.shared.openApplication(at: appURL, configuration: .init()) }
        }
    }

    @Published private(set) var track: Track?
    @Published private(set) var artwork: NSImage?
    @Published private(set) var needsPermission = false

    private let queue = DispatchQueue(label: "navaja.nowplaying")
    private var resync: Timer?
    private var artworkKey: String?
    private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []
    private var isWatched = false
    private var resyncInterval: TimeInterval { isWatched ? 15 : 120 }

    init(track: Track? = nil) {
        self.track = track
    }

    func start() {
        guard observers.isEmpty else { return }
        observe(.init("com.spotify.client.PlaybackStateChanged"), in: DistributedNotificationCenter.default()) { [weak self] note in
            nonisolated(unsafe) let info = note.userInfo ?? [:]
            MainActor.assumeIsolated { self?.spotifyChanged(info) }
        }
        observe(.init("com.apple.Music.playerInfo"), in: DistributedNotificationCenter.default()) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // Si se cierra el reproductor, su notificación de «parado» no siempre llega.
        observe(NSWorkspace.didTerminateApplicationNotification, in: NSWorkspace.shared.notificationCenter) { [weak self] note in
            let bundleID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            MainActor.assumeIsolated {
                if bundleID == self?.track?.player.bundleID { self?.refresh() }
            }
        }
        refresh()
    }

    func stop() {
        observers.forEach { $0.center.removeObserver($0.token) }
        observers = []
        apply(nil, denied: false)
    }

    private func observe(_ name: Notification.Name, in center: NotificationCenter, _ body: @escaping @Sendable (Notification) -> Void) {
        observers.append((center, center.addObserver(forName: name, object: nil, queue: .main, using: body)))
    }

    /// La pestaña está a la vista: solo entonces importa por qué segundo va.
    func setWatched(_ watched: Bool) {
        guard watched != isWatched else { return }
        isWatched = watched
        resync?.invalidate()
        resync = nil
        scheduleResync(playing: track?.isPlaying == true)
        if watched, !observers.isEmpty { refresh() }
    }

    func playPause() { send("playpause") }
    func next() { send("next track") }
    func previous() { send("previous track") }

    /// Spotify manda todo menos la carátula: solo se le pregunta al cambiar de canción.
    private func spotifyChanged(_ info: [AnyHashable: Any]) {
        let state = info["Player State"] as? String
        guard state == "Playing" || state == "Paused", let title = info["Name"] as? String else {
            if track?.player == .spotify { refresh() }
            return
        }
        let duration = (info["Duration"] as? NSNumber)?.doubleValue ?? 0
        let newTrack = Track(
            player: .spotify,
            isPlaying: state == "Playing",
            title: title,
            artist: info["Artist"] as? String ?? "",
            album: info["Album"] as? String ?? "",
            artworkURL: track?.key == "Spotify|\(title)|\(info["Album"] as? String ?? "")" ? track?.artworkURL : nil,
            position: (info["Playback Position"] as? NSNumber)?.doubleValue ?? 0,
            duration: duration / 1000
        )
        // Otro reproductor sonando manda sobre un Spotify en pausa.
        if !newTrack.isPlaying, let current = track, current.player != .spotify, current.isPlaying { return }
        apply(newTrack, denied: false, isArtworkPending: true)
        if newTrack.artworkURL == nil { refresh() }
    }

    /// Pregunta por AppleScript a los reproductores abiertos (nunca abre uno cerrado).
    private func refresh() {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let players = [Player.spotify, .music].filter { running.contains($0.bundleID) }
        guard !players.isEmpty else {
            apply(nil, denied: false)
            return
        }
        queue.async {
            var results: [Track] = []
            var denied = false
            for player in players {
                switch NowPlayingScripts.fetch(player) {
                case let .success(track?): results.append(track)
                case .success(nil): break
                case .failure: denied = true
                }
            }
            let best = results.first(where: \.isPlaying) ?? results.first
            DispatchQueue.main.async {
                // Pudo pararse mientras contestaba el reproductor.
                if !self.observers.isEmpty { self.apply(best, denied: denied && results.isEmpty) }
            }
        }
    }

    /// - Parameter isArtworkPending: Spotify avisa del cambio sin la carátula; llega por URL tras la consulta.
    func apply(_ newTrack: Track?, denied: Bool, isArtworkPending: Bool = false) {
        needsPermission = denied
        track = newTrack
        scheduleResync(playing: newTrack?.isPlaying == true)
        guard let newTrack else {
            artwork = nil
            artworkKey = nil
            return
        }
        guard newTrack.key != artworkKey else { return }
        guard newTrack.player == .music || newTrack.artworkURL != nil else {
            // Mientras llega se queda la anterior; si no tiene (un archivo local), ninguna.
            if !isArtworkPending { (artwork, artworkKey) = (nil, nil) }
            return
        }
        artworkKey = newTrack.key
        loadArtwork(for: newTrack, key: newTrack.key)
    }

    /// Solo mientras suena: en pausa la posición no se mueve.
    private func scheduleResync(playing: Bool) {
        if !playing {
            resync?.invalidate()
            resync = nil
        } else if resync == nil {
            let timer = Timer(timeInterval: resyncInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
            timer.tolerance = resyncInterval / 3
            RunLoop.main.add(timer, forMode: .common)
            resync = timer
        }
    }

    private func loadArtwork(for track: Track, key: String) {
        if let url = track.artworkURL {
            Task {
                let data = try? await URLSession.shared.data(from: url).0
                guard artworkKey == key else { return }
                artwork = data.flatMap(NSImage.init(data:))
                // Sin conexión: que lo intente la próxima consulta.
                if artwork == nil { artworkKey = nil }
            }
        } else if track.player == .music {
            queue.async {
                let image = NowPlayingScripts.musicArtwork()
                DispatchQueue.main.async { if self.artworkKey == key { self.artwork = image } }
            }
        }
    }

    /// El reproductor avisa del cambio con su notificación.
    private func send(_ command: String) {
        guard let player = track?.player else { return }
        queue.async {
            NowPlayingScripts.run("tell application \"\(player.rawValue)\" to \(command)")
        }
    }
}
