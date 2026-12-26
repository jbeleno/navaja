import SwiftUI

/// Barra inferior del editor. Cada botón tiene su tecla.
struct CropToolbar: View {
    @ObservedObject var model: CaptureEditorModel
    @Binding var status: String?
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(status ?? hint)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button(role: .destructive) { onClose() } label: {
                Label("Borrar", systemImage: "trash")
            }
            .keyboardShortcut(.backspace, modifiers: [])
            .help("Descartar la captura sin guardar nada (⌫ o Esc)")
            if model.isModified || model.selection != nil {
                Button("Deshacer") { model.reset(); status = "Imagen original" }
                    .keyboardShortcut("z", modifiers: .command)
            }
            Button {
                model.isPickingColor.toggle()
                model.selection = nil
                status = model.isPickingColor ? "Color: pasa el ratón · clic copia HEX · ⌥clic copia RGB" : nil
            } label: {
                Label("Color", systemImage: "eyedropper")
            }
            .keyboardShortcut("i", modifiers: [])
            .tint(model.isPickingColor ? .accentColor : nil)
            .buttonStyle(.bordered)
            .help("Cuentagotas: ver y copiar el color de un píxel (I)")
            Button("Texto") { recognize() }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(model.isReadingText)
                .help("Copiar el texto de la imagen (⌘T)")
            Button("Guardar") { save() }
                .keyboardShortcut("s", modifiers: .command)
                .help("Guardar un PNG en el Escritorio (⌘S)")
            Button("Copiar") {
                model.copy()
                onClose()
                Toast.show("Captura copiada", kind: .copied)
            }
                .keyboardShortcut("c", modifiers: .command)
                .help("Copiar y cerrar (⌘C)")
            Button("Recortar") { model.applyCrop(); status = "Recortada · Copiar o Guardar para quedártela" }
                .keyboardShortcut(.defaultAction)
                .disabled(model.selection == nil || model.isPickingColor)
        }
        .controlSize(.regular)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var hint: String {
        let size = model.pixelSize
        return "\(Int(size.width)) × \(Int(size.height)) · sin guardar · arrastra para recortar, ⏎ aplica"
    }

    private func save() {
        let saved = model.saveToDesktop()
        status = saved ? "Guardada en el Escritorio" : "No se pudo guardar"
        if saved { Toast.show("Captura guardada en el Escritorio", kind: .saved) }
    }

    private func recognize() {
        status = "Leyendo texto…"
        Task { status = await model.copyText() }
    }
}
