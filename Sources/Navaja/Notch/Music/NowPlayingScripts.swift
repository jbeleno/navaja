import AppKit

/// Los AppleScript de Spotify y Música. Se ejecutan siempre en la misma cola
/// de fondo (`NSAppleScript` no es seguro entre hilos), así que pueden
/// guardarse ya compilados: compilar costaba más que ejecutar.
enum NowPlayingScripts {
    struct Denied: Error {}

    /// Solo se toca desde la cola de `NowPlayingService`.
    nonisolated(unsafe) private static var compiled: [String: NSAppleScript] = [:]

    private static func execute(_ source: String, error: inout NSDictionary?) -> NSAppleEventDescriptor? {
        let script = compiled[source] ?? NSAppleScript(source: source)
        compiled[source] = script
        return script?.executeAndReturnError(&error)
    }

    /// nil = la app está abierta pero parada.
    static func fetch(_ player: NowPlayingService.Player) -> Result<NowPlayingService.Track?, Denied> {
        let artwork = player == .spotify ? "(artwork url of t)" : "\"\""
        // Duración: Spotify la da en milisegundos, Música en segundos.
        let duration = player == .spotify ? "((duration of t) / 1000)" : "(duration of t)"
        let source = """
        tell application "\(player.rawValue)"
            set s to (player state as string)
            if s is "stopped" then return "stopped"
            set t to current track
            return s & linefeed & (name of t) & linefeed & (artist of t) & linefeed & (album of t) & linefeed & \(artwork) & linefeed & (player position as string) & linefeed & (\(duration) as string)
        end tell
        """
        var error: NSDictionary?
        guard let output = execute(source, error: &error)?.stringValue else {
            // -1743: el usuario no ha dado permiso de Automatización.
            if (error?[NSAppleScript.errorNumber] as? Int) == -1743 { return .failure(Denied()) }
            return .success(nil)
        }
        let parts = output.components(separatedBy: "\n")
        guard output != "stopped", parts.count >= 7 else { return .success(nil) }
        return .success(NowPlayingService.Track(
            player: player,
            isPlaying: parts[0] == "playing",
            title: parts[1],
            artist: parts[2],
            album: parts[3],
            artworkURL: URL(string: parts[4]),
            position: number(parts[5]),
            duration: number(parts[6])
        ))
    }

    static func musicArtwork() -> NSImage? {
        let source = "tell application \"Music\" to get raw data of artwork 1 of current track"
        var error: NSDictionary?
        guard let descriptor = execute(source, error: &error), error == nil else { return nil }
        return NSImage(data: descriptor.data)
    }

    @discardableResult
    static func run(_ source: String) -> Bool {
        var error: NSDictionary?
        _ = execute(source, error: &error)
        return error == nil
    }

    /// AppleScript escribe los decimales con la coma del idioma del Mac.
    private static func number(_ text: String) -> Double {
        Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
    }
}
