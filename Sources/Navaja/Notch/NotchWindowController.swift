import AppKit
import Combine
import os

/// El notch de una pantalla: su ventana y cuándo abrirlo y cerrarlo.
///
/// - Abrir: el ratón se queda 120 ms en la zona del notch.
/// - Cerrar: el ratón sale de la forma abierta (con 12 px de margen) y no
///   vuelve en 250 ms. Si vuelve antes, no se cierra.
/// - Con el teclado (⌃⌥N, o escribiendo en un campo suyo) se cierra con Esc o
///   con un clic fuera; el ratón ya no manda.
/// - Mientras está abierto se mira la posición del ratón 30 veces por
///   segundo: macOS no avisa de los movimientos sobre la propia ventana de
///   Navaja, y fiarse solo de esos avisos lo cerraba con el ratón encima.
/// - La ventana crece al abrir y encoge cuando la animación de cierre ha
///   terminado, para que la parte vacía no tape la barra de menús.
@MainActor
final class NotchWindowController {
    let model: NotchModel
    private let panel: NotchPanel
    private let services: NotchServices
    private var music: NowPlayingService { services.music }
    private var lastMouse = NSPoint.zero
    private var hoverTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var shrinkTask: Task<Void, Never>?
    /// Cerrándose: hasta que la ventana encoge.
    private var isShrinking = false
    /// Se cerró con el ratón encima: hasta que salga y vuelva, no se reabre.
    private var waitsForMouseToLeave = false
    private var tracker: Timer?
    private var noticeTask: Task<Void, Never>?
    private var subscriptions: Set<AnyCancellable> = []
    /// `log stream --predicate 'subsystem == "com.jesusbeleno.navaja"'`
    private static let log = Logger(subsystem: "com.jesusbeleno.navaja", category: "notch")

    /// Margen alrededor del notch abierto para que se vea su sombra.
    private static let shadowMargin = CGSize(width: 24, height: 28)
    /// Lo que tarda en asentarse la animación antes de encoger la ventana.
    private static let settleTime: Duration = .milliseconds(450)

    init(geometry: NotchGeometry, services: NotchServices, makePanel: (NSRect) -> NotchPanel = { NotchPanel(frame: $0) }) {
        model = NotchModel(geometry: geometry)
        self.services = services
        panel = makePanel(geometry.closedWindowFrame(NotchGeometry.wings(musicPlaying: false)))
        panel.contentView = FirstMouseHostingView(rootView: NotchRootView(
            model: model, services: services, collapse: { [weak self] in self?.collapse() }
        ))
        panel.orderFrontRegardless()

        // Arrastrar un archivo encima abre el estante.
        model.$isDropTargeted.removeDuplicates().sink { [weak self] targeted in
            if targeted { self?.expand(tab: .shelf) }
        }.store(in: &subscriptions)
        // Con música sonando, el notch cerrado crece para enseñarla.
        services.music.$track.map { $0?.isPlaying == true }.removeDuplicates().dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.resizeClosedFrame() }
        }.store(in: &subscriptions)
        Publishers.CombineLatest3(model.$isExpanded, model.$isDrivenByKeys, model.$isWriting)
            .map { $0 && ($1 || $2) }.removeDuplicates().sink { [weak self] wanted in
                wanted ? self?.panel.takeKeyboard() : self?.panel.returnKeyboard()
            }.store(in: &subscriptions)
        model.$isExpanded.combineLatest(model.$tab) { $0 ? $1 : nil }.removeDuplicates().sink { [weak self] tab in
            guard let self else { return }
            self.services.activity.show(tab, in: self.model)
        }.store(in: &subscriptions)
        panel.onKeyboardLost = { [weak self] in self?.collapse() }
        panel.onKey = { [weak self] in self?.press($0) ?? false }
        resizeClosedFrame()
    }

    /// ⌃⌥N: abre con el teclado o, si ya lo tenía, cierra.
    func toggleWithKeyboard() {
        if model.isExpanded, model.isDrivenByKeys { return collapse() }
        expand()
        model.isDrivenByKeys = true
        VoiceOver.announce("Notch, \(model.tab.rawValue)")
    }

    private func press(_ event: NSEvent) -> Bool {
        guard let key = NotchKey(event, tab: model.tab, isWriting: panel.firstResponder is NSText) else { return false }
        // Con la navegación por teclado de macOS, espacio e intro pulsan el botón que tenga el foco.
        if NSApp.isFullKeyboardAccessEnabled, key == .playPause || key == .write { return false }
        switch key {
        case .close: collapse()
        case let .move(step): select { model.moveTab(step) }
        case let .tab(tab): select { model.tab = tab }
        case .playPause: music.playPause()
        case .write: model.isWriting = true
        }
        return true
    }

    private func select(_ change: () -> Void) {
        change()
        VoiceOver.announce(model.tab.rawValue)
    }

    /// Para siempre: la pantalla ya no está o el notch se ha desactivado.
    func close() {
        [hoverTask, collapseTask, shrinkTask, noticeTask].forEach { $0?.cancel() }
        stopTracking()
        closeModel()
        panel.orderOut(nil)
    }

    var isTracking: Bool { tracker != nil }

    /// Lo llama el vigilante global del ratón (y el de 30 Hz si está abierto).
    func mouseMoved(to point: NSPoint) {
        lastMouse = point
        if model.isExpanded {
            let inside = visibleExpandedFrame.insetBy(dx: -12, dy: -12).contains(point)
            if inside || model.isDropTargeted || model.isAdjusting || model.wantsKeyboard {
                collapseTask?.cancel()
                collapseTask = nil
            } else if collapseTask == nil {
                collapseTask = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    collapse()
                }
            }
        } else if model.geometry.hotZone.contains(point) {
            // Solo la zona del notch cerrado: la ventana sigue grande un
            // momento tras cerrarse y con ella se reabría desde lejos.
            guard hoverTask == nil, !waitsForMouseToLeave else { return }
            // Volver mientras se cierra es arrepentirse: se reabre desde donde vaya, sin espera.
            if isShrinking { return expand() }
            hoverTask = Task {
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                let now = NSEvent.mouseLocation
                Self.log.notice("abre: ratón \(Int(point.x)),\(Int(point.y)) → \(Int(now.x)),\(Int(now.y)) · zona \(NSStringFromRect(self.model.geometry.hotZone), privacy: .public) · ventana \(NSStringFromRect(self.panel.frame), privacy: .public) · delante \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "-", privacy: .public)")
                expand()
            }
        } else {
            waitsForMouseToLeave = false
            hoverTask?.cancel()
            hoverTask = nil
        }
    }

    /// Enseña un aviso unos segundos. Con el notch abierto no hace falta:
    /// devuelve false y sale la cápsula de siempre.
    func showNotice(_ text: String, kind: Toast.Kind) -> Bool {
        guard !model.isExpanded else { return false }
        noticeTask?.cancel()
        // La ventana se queda grande para el aviso y encoge al irse.
        stopClosing()
        stopTracking()
        model.notice = NotchModel.Notice(text: text, kind: kind)
        let size = model.geometry.noticeSize(for: text)
        let window = model.geometry.frame(for: CGSize(width: size.width + Self.shadowMargin.width * 2, height: size.height))
        if window.width > panel.frame.width || window.height > panel.frame.height {
            panel.setFrame(window, display: true)
        }
        noticeTask = Task {
            try? await Task.sleep(for: kind.duration(for: text))
            guard !Task.isCancelled else { return }
            model.notice = nil
            try? await Task.sleep(for: Self.settleTime)
            guard !Task.isCancelled, model.notice == nil else { return }
            resizeClosedFrame()
        }
        return true
    }

    func expand(tab: NotchModel.Tab? = nil) {
        noticeTask?.cancel()
        model.notice = nil
        hoverTask = nil
        collapseTask?.cancel()
        collapseTask = nil
        stopClosing()
        if let tab { model.tab = tab }
        guard !model.isExpanded else { return }
        // Con música sonando y sin pestaña pedida, se abre por la música.
        if tab == nil, music.track?.isPlaying == true { model.tab = .music }
        panel.setFrame(expandedWindowFrame, display: true)
        model.isExpanded = true
        startTracking()
        services.shelf.pruneMissing()
    }

    func collapse() {
        [hoverTask, collapseTask].forEach { $0?.cancel() }
        collapseTask = nil
        hoverTask = nil
        guard model.isExpanded else { return }
        closeModel()
        waitsForMouseToLeave = model.geometry.hotZone.contains(lastMouse)
        isShrinking = true
        shrinkTask = Task {
            try? await Task.sleep(for: Self.settleTime)
            guard !Task.isCancelled, !model.isExpanded else { return }
            isShrinking = false
            stopTracking()
            resizeClosedFrame()
        }
    }

    private func stopClosing() {
        shrinkTask?.cancel()
        isShrinking = false
    }

    private func closeModel() {
        model.isExpanded = false
        model.isAdjusting = false
        model.isDrivenByKeys = false
        model.isWriting = false
    }

    private func startTracking() {
        guard tracker == nil else { return }
        tracker = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.track() }
        }
    }

    private func stopTracking() {
        tracker?.invalidate()
        tracker = nil
    }

    private func track() {
        let point = NSEvent.mouseLocation
        // Sobre la propia ventana la mascota tampoco se entera de otro modo.
        if point != lastMouse { services.mascot.mouseMoved(to: point) }
        mouseMoved(to: point)
    }

    /// La forma negra abierta, sin el margen de la sombra.
    private var visibleExpandedFrame: NSRect {
        model.geometry.frame(for: NotchGeometry.expandedSize)
    }

    private var expandedWindowFrame: NSRect {
        let size = NotchGeometry.expandedSize
        return model.geometry.frame(for: CGSize(width: size.width + Self.shadowMargin.width * 2, height: size.height + Self.shadowMargin.height))
    }

    /// Al cambiar el ancho cerrado (música sí/no), la ventana crece al
    /// instante pero solo encoge tras la animación, para no recortarla.
    private func resizeClosedFrame() {
        guard !model.isExpanded, model.notice == nil else { return }
        let target = model.geometry.closedWindowFrame(NotchGeometry.wings(musicPlaying: music.track?.isPlaying == true))
        if target.width >= panel.frame.width {
            panel.setFrame(target, display: true)
        } else {
            Task {
                try? await Task.sleep(for: Self.settleTime)
                guard !model.isExpanded else { return }
                panel.setFrame(target, display: true)
            }
        }
    }
}
