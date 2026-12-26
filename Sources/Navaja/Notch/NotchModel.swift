import Foundation

/// Estado del notch de una pantalla.
@MainActor
final class NotchModel: ObservableObject {
    enum Tab: String, CaseIterable {
        case music = "Música"
        case reminders = "Recordatorios"
        case shelf = "Estante"
        case mirror = "Espejo"
        case energy = "Energía"
        case network = "Red"
        case system = "Mac"
        case navaja = "Navaja"

        var symbol: String {
            switch self {
            case .music: "music.note"
            case .reminders: "checklist"
            case .shelf: "tray.full"
            case .mirror: "web.camera"
            case .energy: "cup.and.saucer"
            case .network: "wifi"
            case .system: "cpu"
            case .navaja: "wrench.and.screwdriver"
            }
        }
    }

    /// A cada lado de la cámara del notch real caben unas pocas pestañas.
    static let leftTabs: [Tab] = [.music, .reminders, .shelf, .mirror]
    static let rightTabs: [Tab] = [.energy, .network, .system, .navaja]
    /// De izquierda a derecha, como se ven.
    static let tabs = leftTabs + rightTabs

    /// Arrastrando el control de opacidad: el notch no se cierra aunque el ratón se salga.
    @Published var isAdjusting = false
    @Published var isExpanded = false
    @Published var tab = Tab.music {
        didSet { if tab != oldValue { isWriting = false } }
    }
    @Published var isDropTargeted = false
    /// Abierto desde el teclado: las flechas y los números son suyos.
    @Published var isDrivenByKeys = false
    /// Escribiendo en un campo del notch.
    @Published var isWriting = false
    /// Con el teclado en el notch no se cierra al salir el ratón, sino con Esc o un clic fuera.
    var wantsKeyboard: Bool { isExpanded && (isDrivenByKeys || isWriting) }
    /// Aviso corto que el notch enseña unos segundos («Copiado»…).
    @Published var notice: Notice?
    let geometry: NotchGeometry

    struct Notice: Equatable {
        let id = UUID()
        let text: String
        let kind: Toast.Kind

        static func == (lhs: Notice, rhs: Notice) -> Bool { lhs.id == rhs.id }
    }

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    /// La siguiente pestaña o la anterior, dando la vuelta.
    func moveTab(_ step: Int) {
        let current = Self.tabs.firstIndex(of: tab) ?? 0
        tab = Self.tabs[(current + step + Self.tabs.count) % Self.tabs.count]
    }
}
