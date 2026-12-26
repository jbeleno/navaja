import SwiftUI

/// Lo que hace Navaja, desde el notch.
struct NotchActions {
    let captureArea: () -> Void
    let captureScreen: () -> Void
    let captureText: () -> Void
    let openClipboard: () -> Void
    let openVault: () -> Void
    let pickColor: () -> Void
}

/// Pestaña «Navaja»: accesos rápidos y lo último del portapapeles.
struct NavajaTab: View {
    @ObservedObject var history: ClipboardHistory
    let actions: NotchActions
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                tile("rectangle.dashed", "Área", actions.captureArea)
                tile("display", "Pantalla", actions.captureScreen)
                tile("text.viewfinder", "Texto", actions.captureText)
                tile("eyedropper", "Color", actions.pickColor)
                tile("doc.on.clipboard", "Historial", actions.openClipboard)
                tile("lock.fill", "Bóveda", actions.openVault)
            }
            Text(history.items.isEmpty ? "Lo último que copies saldrá aquí" : "Último copiado · clic para volver a copiarlo")
                .font(NotchStyle.caption)
                .foregroundStyle(NotchStyle.secondary)
            HStack(spacing: 6) {
                ForEach(history.items.prefix(3)) { item in
                    RecentClip(item: item, store: history.store)
                        .pressable {
                            history.copyToPasteboard(item)
                            Toast.show("Copiado", kind: .copied)
                        }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// Cierra el notch antes de la acción, para que no salga en la captura.
    private func tile(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button {
            close()
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                action()
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 16)).frame(height: 18)
                Text(title).font(NotchStyle.caption)
            }
        }
        .buttonStyle(TileStyle())
    }
}

private struct TileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Tile(configuration: configuration) }

    private struct Tile: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(isHovered ? NotchStyle.hover : NotchStyle.fill, in: RoundedRectangle(cornerRadius: 14))
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.95 : 1)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
                .onHover { isHovered = $0 }
        }
    }
}

private struct RecentClip: View {
    let item: ClipItem
    let store: ClipStore

    var body: some View {
        Group {
            if item.kind == .image, let file = item.imageFile, let image = store.image(named: file, size: .small) {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Text(ClipSearch.snippet(item.text ?? "", tokens: []))
                    .font(NotchStyle.caption)
                    .lineLimit(2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 42)
        .background(NotchStyle.fill)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
    }
}
