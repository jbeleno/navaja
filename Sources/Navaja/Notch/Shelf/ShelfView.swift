import SwiftUI
import UniformTypeIdentifiers

/// Pestaña «Estante»: los archivos soltados en el notch. Arrástralos fuera
/// para usarlos; doble clic los abre.
struct ShelfView: View {
    @ObservedObject var shelf: ShelfStore

    var body: some View {
        if shelf.files.isEmpty {
            NotchMessage(symbol: "tray.and.arrow.down", text: "Arrastra archivos al notch para dejarlos aquí")
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(NotchStyle.faint, style: StrokeStyle(lineWidth: 1, dash: [5])))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(shelf.files, id: \.self) { ShelfItem(url: $0, shelf: shelf) }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.never)
                HStack {
                    Text("\(shelf.files.count) en el estante · \(shelf.files.count == 1 ? "arrástralo" : "arrástralos") a donde quieras")
                        .accessibilityLabel("\(shelf.files.count) en el estante")
                    Spacer()
                    Button("Vaciar") { shelf.clear() }.buttonStyle(ChipStyle())
                }
                .font(NotchStyle.caption)
                .foregroundStyle(NotchStyle.secondary)
            }
        }
    }
}

private struct ShelfItem: View {
    let url: URL
    let shelf: ShelfStore
    @State private var hovered = false

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 40, height: 40)
            Text(url.lastPathComponent)
                .font(NotchStyle.caption)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 84)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 12).fill(hovered ? NotchStyle.fill : .clear))
        .overlay(alignment: .topTrailing) {
            if hovered {
                Button { shelf.remove(url) } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 14)).frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .offset(x: 4, y: -4)
                .help("Quitar del estante (no borra el archivo)")
            }
        }
        .onHover { hovered = $0 }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
        .contextMenu {
            Button("Abrir") { NSWorkspace.shared.open(url) }
            Button("Mostrar en el Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Divider()
            Button("Quitar del estante") { shelf.remove(url) }
        }
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .help(url.path)
        .accessibilityElement(children: .combine)
        .accessibilityAction { NSWorkspace.shared.open(url) }
        .accessibilityAction(named: "Quitar del estante") { shelf.remove(url) }
    }
}
