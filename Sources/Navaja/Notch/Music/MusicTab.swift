import SwiftUI

/// Pestaña «Música» del notch, con todo el espacio para ella: carátula
/// grande, canción, progreso y controles grandes.
struct MusicTab: View {
    @ObservedObject var music: NowPlayingService

    var body: some View {
        if let track = music.track {
            HStack(spacing: 18) {
                Artwork(image: music.artwork, size: 118)
                    .pressable { track.player.open() }
                    .help("Abrir \(track.player.name)")
                    .accessibilityLabel("Abrir \(track.player.name)")
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 15, weight: .semibold))
                        .tracking(-0.2)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .help(track.title)
                    Text(track.artist)
                        .font(NotchStyle.body)
                        .foregroundStyle(NotchStyle.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    // Un vistazo por segundo, solo con esta pestaña a la vista.
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        SongProgress(position: track.position(at: context.date), duration: track.duration)
                    }
                    HStack(spacing: 14) {
                        control("backward.fill", "Anterior", size: 15) { music.previous() }
                        control(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "Pausar" : "Reproducir", size: 22) { music.playPause() }
                        control("forward.fill", "Siguiente", size: 15) { music.next() }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 118)
            }
            .frame(maxHeight: .infinity)
        } else {
            silence
        }
    }

    @ViewBuilder
    private var silence: some View {
        if music.needsPermission {
            NotchMessage(symbol: "lock", text: "Navaja no tiene permiso para controlar Spotify ni Música.") {
                Button("Abrir Ajustes") { Permissions.openSettings(.automation) }
            }
        } else {
            NotchMessage(symbol: "music.note", text: "Nada sonando en Spotify ni en Música") {
                ForEach(NowPlayingService.Player.installed, id: \.self) { player in
                    Button("Abrir \(player.name)") { player.open() }
                }
            }
        }
    }

    private func control(_ symbol: String, _ label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: 40, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(label)
    }
}

struct Artwork: View {
    let image: NSImage?
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "music.note").font(.system(size: size * 0.4)).foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.white.opacity(0.1))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.14))
    }
}

private struct SongProgress: View {
    let position: Double
    let duration: Double

    var body: some View {
        VStack(spacing: 4) {
            LevelBar(value: position / max(duration, 1))
            HStack {
                Text(format(position))
                Spacer()
                Text("-" + format(max(duration - position, 0)))
            }
            .font(NotchStyle.caption.monospacedDigit())
            .foregroundStyle(NotchStyle.secondary)
        }
    }

    private func format(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
