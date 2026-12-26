import SwiftUI

/// Una fila del historial: icono del tipo, el texto en una línea con lo
/// buscado resaltado, si está fijada y hace cuánto se copió.
struct ClipRow: View {
    let item: ClipItem
    let store: ClipStore
    let tokens: [String]
    let isSelected: Bool
    /// Con ⌘ y este número se copia sin bajar hasta ella.
    let shortcut: Int?

    var body: some View {
        HStack(spacing: 8) {
            leading
                .frame(width: 32, height: 24)
            label
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                if item.isPinned { Image(systemName: "pin.fill").font(.system(size: 9)).accessibilityLabel("Fijado") }
                Text(age)
                if let shortcut { Text("⌘\(shortcut)").monospacedDigit().opacity(0.7).accessibilityHidden(true) }
            }
            .font(.system(size: 11))
            .fixedSize()
            .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.9)) : AnyShapeStyle(.secondary))
        }
        .font(.system(size: 13))
        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor : .clear)
        )
        .contentShape(Rectangle())
    }

    private var age: String {
        // Con segundos, lo recién copiado saldría como «dentro de 0 s».
        Date().timeIntervalSince(item.date) < 60 ? "ahora" : item.date.formatted(.relative(presentation: .numeric, unitsStyle: .narrow))
    }

    private var image: NSImage? {
        guard item.kind == .image, let file = item.imageFile else { return nil }
        return store.image(named: file, size: .small)
    }

    @ViewBuilder
    private var leading: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 32, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.15)))
        } else {
            Image(systemName: item.isLink ? "link" : "text.alignleft")
                .font(.system(size: 12))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.9)) : AnyShapeStyle(.tertiary))
        }
    }

    /// De una imagen, su tamaño y lo que pone en ella: así se distingue una captura de otra.
    private var line: String {
        guard let file = item.imageFile else { return ClipSearch.snippet(item.text ?? "", tokens: tokens) }
        let size = store.pixelSize(of: file).map { " \(Int($0.width)) × \(Int($0.height))" } ?? ""
        let words = ClipSearch.snippet(item.recognizedText ?? "", tokens: tokens)
        return "Imagen" + size + (words.isEmpty ? "" : " · \(words)")
    }

    private var label: some View {
        // Sobre la fila azul el resaltado va en blanco para que se lea.
        Text(ClipSearch.highlighted(line, tokens: tokens, tint: isSelected ? .white : .accentColor))
            .lineLimit(1)
            .truncationMode(.tail)
    }
}
