import AVFoundation
import SwiftUI

/// Pestaña «Espejo»: la cámara frontal como un espejo (imagen invertida),
/// encendida solo mientras se ve.
struct MirrorTab: View {
    @ObservedObject var camera: MirrorCamera

    var body: some View {
        Group {
            switch camera.access {
            case .granted:
                CameraPreview(session: camera.session)
                    .scaleEffect(x: -1, y: 1)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(NotchStyle.track))
                    .accessibilityLabel("Lo que ve la cámara")
            case .unknown:
                NotchMessage(symbol: "camera", text: "Para verte, Navaja necesita la cámara.\nSolo se enciende mientras miras esta pestaña.") {
                    Button("Permitir cámara") { camera.requestAccess() }
                }
            case .denied:
                NotchMessage(symbol: "video.slash", text: "Navaja no tiene permiso para usar la cámara.") {
                    Button("Abrir Ajustes") { Permissions.openSettings(.camera) }
                }
            case .noCamera:
                NotchMessage(symbol: "video.slash", text: "No encuentro ninguna cámara conectada.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// La imagen en vivo de la cámara (capa de vista previa de AVFoundation).
private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
