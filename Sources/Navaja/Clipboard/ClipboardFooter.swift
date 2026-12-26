import SwiftUI

/// El pie del historial: cuántos hay, deshacer y las teclas.
struct ClipboardFooter: View {
    @ObservedObject var browser: ClipboardBrowser
    @ObservedObject var history: ClipboardHistory

    var body: some View {
        HStack(spacing: 12) {
            if history.canUndo {
                Button("Deshacer borrado ⌘Z") { browser.undoRemove() }.buttonStyle(.link)
            } else {
                Text(count)
            }
            Spacer()
            KeyHint(keys: "⏎", label: "Copiar")
            KeyHint(keys: "⌥⏎", label: "Pegar")
            KeyHint(keys: "⌘1–9", label: "Copiar esa")
            KeyHint(keys: "⌘P", label: browser.selected?.isPinned == true ? "Soltar" : "Fijar")
            KeyHint(keys: "⌘⌫", label: "Borrar")
            KeyHint(keys: "⌃⇥", label: "Filtro")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private var count: String {
        let total = history.items.count
        let noun = total == 1 ? "elemento" : "elementos"
        return browser.results.count == total ? "\(total) \(noun)" : "\(browser.results.count) de \(total)"
    }
}

private struct KeyHint: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Text(keys)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 3))
            Text(label)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Sin permiso para leer lo que copian otras apps el historial se queda parado, y sin este aviso no se sabría.
struct ClipAccessNotice: View {
    let access: ClipboardHistory.Access

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
            Text(access == .denied
                 ? "macOS no deja a Navaja leer lo que copias: no se guarda nada nuevo."
                 : "macOS pregunta cada vez que Navaja lee lo que copias.")
            Spacer()
            Button("Abrir Ajustes") { Permissions.openSettings(.pasteboard) }
        }
        .font(.callout)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.12))
    }
}
