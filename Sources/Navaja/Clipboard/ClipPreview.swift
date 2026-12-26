import SwiftUI

/// Panel derecho: el elemento seleccionado completo para leerlo, con las
/// coincidencias de la búsqueda resaltadas y sus datos abajo.
struct ClipPreview: View {
    let item: ClipItem
    let store: ClipStore
    let tokens: [String]

    private var image: NSImage? {
        guard item.kind == .image, let file = item.imageFile else { return nil }
        return store.image(named: file, size: .preview)
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider().opacity(0.6)
            details
        }
    }

    @ViewBuilder
    private var content: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                Text(ClipSearch.highlighted(String((item.text ?? "").prefix(ClipSearch.maxCharacters)), tokens: tokens))
                    .font(.system(size: 13))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
        }
    }

    private var details: some View {
        HStack(spacing: 16) {
            ForEach(facts, id: \.0) { label, value in
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).foregroundStyle(.secondary)
                    Text(value)
                }
                .accessibilityElement(children: .combine)
            }
            Spacer()
        }
        .font(.system(size: 11))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var facts: [(String, String)] {
        let copied = ("Copiado", item.date.formatted(date: .abbreviated, time: .shortened))
        if let file = item.imageFile, let size = store.pixelSize(of: file) {
            let words = item.recognizedText?.split(whereSeparator: \.isWhitespace).count ?? 0
            return [copied, ("Tamaño", "\(Int(size.width)) × \(Int(size.height)) px")]
                + (words > 0 ? [("Texto", words == 1 ? "1 palabra" : "\(words.formatted()) palabras")] : [])
        }
        let text = item.text ?? ""
        var result = [
            copied,
            ("Caracteres", text.count.formatted()),
            ("Palabras", text.split(whereSeparator: \.isWhitespace).count.formatted()),
            ("Líneas", text.split(whereSeparator: \.isNewline).count.formatted()),
        ]
        if text.count > ClipSearch.maxCharacters {
            result.append(("Vista", "primeros \(ClipSearch.maxCharacters.formatted())"))
        }
        return result
    }
}
