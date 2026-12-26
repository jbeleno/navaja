import SwiftUI
import UniformTypeIdentifiers

/// El notch. Una sola forma, negra cerrada y de cristal abierta (`NotchGlass`),
/// cuyo tamaño anima entre los dos estados;
/// el contenido vive dentro, a tamaño final, y la forma lo va descubriendo
/// al crecer (nunca asoma por fuera). Sin rebote: se abre al pasar el ratón,
/// no con un gesto con impulso.
struct NotchRootView: View {
    @ObservedObject var model: NotchModel
    let services: NotchServices
    @ObservedObject private var music: NowPlayingService
    @ObservedObject private var stage: MascotStage
    @ObservedObject private var companion: MascotCompanion
    let collapse: () -> Void

    init(model: NotchModel, services: NotchServices, collapse: @escaping () -> Void) {
        self.model = model
        self.services = services
        music = services.music
        stage = services.mascot.stage
        companion = services.mascot.companion
        self.collapse = collapse
    }

    private var hasCharacter: Bool { companion.line != nil && !stage.isCharacterMissing }
    private var liveActivity: Bool { music.track?.isPlaying == true }
    private var wings: NotchGeometry.Wings { NotchGeometry.wings(musicPlaying: liveActivity, walking: stage.leftWingOpen) }
    /// Cerrado, la forma se corre hacia la mascota; abierto o con aviso, centrada.
    private var shapeOffset: CGFloat {
        model.isExpanded || model.notice != nil ? 0 : NotchGeometry.closedOffset(wings)
    }

    private var size: CGSize {
        if model.isExpanded { return NotchGeometry.expandedSize }
        if let notice = model.notice { return model.geometry.noticeSize(for: notice.text) }
        return model.geometry.closedSize(wings)
    }

    private var shape: NotchShape { NotchShape(bottomRadius: model.isExpanded ? 34 : 9) }

    /// Amortiguación 1: llega sin pasarse. Con «reducir movimiento», fundido.
    private var motion: Animation {
        Motion.isReduced()
            ? .easeInOut(duration: 0.18)
            : .spring(response: 0.34, dampingFraction: 1)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if model.isExpanded {
                NotchExpandedView(model: model, services: services, collapse: collapse)
                    .frame(width: NotchGeometry.expandedSize.width, height: NotchGeometry.expandedSize.height)
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.08)),
                        removal: .opacity.animation(.easeIn(duration: 0.08))
                    ))
            } else if let notice = model.notice {
                NotchNoticeView(notice: notice, notchHeight: model.geometry.notchSize.height)
                    .frame(width: size.width, height: size.height)
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.1)),
                        removal: .opacity.animation(.easeIn(duration: 0.1))
                    ))
            } else if liveActivity {
                closedActivity
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(background)
        .clipShape(shape)
        .background(shape.fill(.black).shadow(color: .black.opacity(model.isExpanded ? 0.4 : 0), radius: 12, y: 6))
        .offset(x: shapeOffset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .top) { mascotView }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .animation(motion, value: model.isExpanded)
        .animation(motion, value: liveActivity)
        .animation(motion, value: stage.leftWingOpen)
        .animation(motion, value: model.notice)
        .onDrop(of: [.fileURL], isTargeted: $model.isDropTargeted, perform: receive)
    }

    /// El cristal solo existe con el notch abierto; el negro lo destapa al
    /// abrir y lo vuelve a tapar antes de que la forma encoja.
    private var background: some View {
        ZStack {
            if model.isExpanded { NotchGlass(shape: shape, solidHeight: model.geometry.tabRowHeight) }
            Color.black
                .opacity(model.isExpanded ? 0 : 1)
                .animation(.easeOut(duration: model.isExpanded ? 0.25 : 0.1), value: model.isExpanded)
        }
    }

    /// Cerrado con música: la carátula en el ala izquierda (la derecha es de la mascota).
    private var closedActivity: some View {
        HStack {
            Artwork(image: music.artwork, size: 20)
            Spacer()
        }
        .padding(.horizontal, 8)
    }

    /// Fuera del recorte de la forma, para que sus notas y destellos no se corten.
    /// Ocupa todo el notch cerrado con sus dos alas (para pasearse de un lado
    /// al otro), siempre del mismo tamaño: así sus animaciones no se recolocan
    /// cuando las alas cambian. Al abrir se queda donde está: sus alas caen
    /// justo entre la cámara y los iconos.
    private var mascotView: some View {
        MascotView(brain: services.mascot, hasCharacter: hasCharacter)
            .id(hasCharacter)
            .frame(width: model.geometry.notchSize.width + 2 * NotchGeometry.mascotWing, height: model.geometry.notchSize.height)
    }

    private func receive(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in
                guard let url, url.isFileURL else { return }
                DispatchQueue.main.async { services.shelf.add([url]) }
            }
        }
        model.tab = .shelf
        return true
    }
}
