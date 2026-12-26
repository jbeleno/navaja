import SwiftUI

/// Editor que se abre tras capturar: arrastras sobre la imagen para elegir
/// el recorte (dentro de la selección la mueves) y ⏎ recorta. En modo Color
/// (tecla I) el ratón enseña una lupa con el color y un clic lo copia.
struct CropEditorView: View {
    @ObservedObject var model: CaptureEditorModel
    let onClose: () -> Void

    @State private var dragStart: CGRect?
    @State private var isMoving = false
    @State private var status: String?
    /// Dónde está el ratón sobre la imagen, para la lupa del modo Color.
    @State private var hover: CGPoint?

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let frame = fittedFrame(for: model.image.size, in: geometry.size)
                ZStack(alignment: .topLeading) {
                    Image(nsImage: model.image)
                        .resizable()
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .shadow(radius: 6)
                    if let selection = model.selection, !model.isPickingColor {
                        CropOverlay(selection: denormalize(selection, in: frame), image: frame, size: model.selectionPixelSize)
                    }
                    if model.isPickingColor, let hover, frame.contains(hover) {
                        loupe(at: hover, in: frame, container: geometry.size)
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
                .contentShape(Rectangle())
                .gesture(cropGesture(in: frame), including: model.isPickingColor ? .none : .all)
                .onContinuousHover { phase in
                    switch phase {
                    case let .active(location):
                        hover = location
                        if model.isPickingColor, frame.contains(location) { NSCursor.crosshair.set() } else { NSCursor.arrow.set() }
                    case .ended:
                        hover = nil
                        NSCursor.arrow.set()
                    }
                }
                .onTapGesture { location in
                    guard model.isPickingColor, frame.contains(location) else { return }
                    pickColor(at: location, in: frame)
                }
            }
            .padding(16)
            Divider().opacity(0.6)
            CropToolbar(model: model, status: $status, onClose: onClose)
        }
        .background(VisualEffectBackground())
    }

    /// La lupa sigue al ratón, abajo a la derecha, y se da la vuelta cerca de los bordes.
    @ViewBuilder
    private func loupe(at location: CGPoint, in frame: CGRect, container: CGSize) -> some View {
        let point = normalize(location, in: frame)
        if let sampler = model.sampler, let patch = sampler.patch(at: point, radius: 5), let color = sampler.color(at: point) {
            let height = ColorLoupe.size + 40
            let x = location.x + 20 + ColorLoupe.size > container.width ? location.x - 20 - ColorLoupe.size : location.x + 20
            let y = location.y + 20 + height > container.height ? location.y - 20 - height : location.y + 20
            ColorLoupe(patch: patch, color: color).offset(x: x, y: y)
        }
    }

    /// Clic: copia el HEX. Con ⌥: copia el RGB.
    private func pickColor(at location: CGPoint, in frame: CGRect) {
        guard let color = model.sampler?.color(at: normalize(location, in: frame)) else { return }
        let asRGB = NSEvent.modifierFlags.contains(.option)
        color.copy(asRGB: asRGB)
        model.lastPicked = color
        status = "\(color.hex) · \(color.rgb) · copiado el \(asRGB ? "RGB" : "HEX")"
    }

    private func cropGesture(in frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let start = normalize(value.startLocation, in: frame)
                let current = normalize(value.location, in: frame)
                if dragStart == nil {
                    isMoving = model.selection?.contains(start) ?? false
                    dragStart = model.selection ?? .zero
                }
                guard let initial = dragStart else { return }
                if isMoving {
                    var moved = initial.offsetBy(dx: current.x - start.x, dy: current.y - start.y)
                    moved.origin.x = min(max(moved.minX, 0), 1 - moved.width)
                    moved.origin.y = min(max(moved.minY, 0), 1 - moved.height)
                    model.selection = moved
                } else {
                    model.selection = CGRect(
                        x: min(start.x, current.x), y: min(start.y, current.y),
                        width: abs(current.x - start.x), height: abs(current.y - start.y)
                    )
                }
            }
            .onEnded { _ in
                dragStart = nil
                if let selection = model.selection, selection.width < 0.01 || selection.height < 0.01 {
                    model.selection = nil
                }
            }
    }

    /// La imagen cabe entera y centrada; nunca se amplía por encima de su tamaño.
    private func fittedFrame(for imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let scale = min(container.width / imageSize.width, container.height / imageSize.height, 1)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (container.width - size.width) / 2, y: (container.height - size.height) / 2,
            width: size.width, height: size.height
        )
    }

    private func normalize(_ point: CGPoint, in frame: CGRect) -> CGPoint {
        CGPoint(
            x: min(max((point.x - frame.minX) / frame.width, 0), 1),
            y: min(max((point.y - frame.minY) / frame.height, 0), 1)
        )
    }

    private func denormalize(_ rect: CGRect, in frame: CGRect) -> CGRect {
        CGRect(
            x: frame.minX + rect.minX * frame.width, y: frame.minY + rect.minY * frame.height,
            width: rect.width * frame.width, height: rect.height * frame.height
        )
    }
}

/// Oscurece lo que queda fuera del recorte y muestra su tamaño.
private struct CropOverlay: View {
    let selection: CGRect
    let image: CGRect
    let size: CGSize?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.addRect(image)
                path.addRect(selection)
            }
            .fill(.black.opacity(0.5), style: FillStyle(eoFill: true))
            Rectangle()
                .strokeBorder(.white, lineWidth: 1.5)
                .frame(width: selection.width, height: selection.height)
                .offset(x: selection.minX, y: selection.minY)
            if let size {
                Text("\(Int(size.width)) × \(Int(size.height))")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 4))
                    .offset(x: selection.minX, y: max(selection.minY - 22, image.minY))
            }
        }
        .allowsHitTesting(false)
    }
}
