import SwiftUI

/// El notch abierto: la fila de pestañas, el nombre de la sección y su contenido.
struct NotchExpandedView: View {
    @ObservedObject var model: NotchModel
    let services: NotchServices
    @ObservedObject private var music: NowPlayingService
    @ObservedObject private var reminders: RemindersService
    @ObservedObject private var keepAwake: KeepAwake
    @AppStorage(NotchOpacity.key) private var opacity = NotchOpacity.standard
    let collapse: () -> Void

    init(model: NotchModel, services: NotchServices, collapse: @escaping () -> Void) {
        self.model = model
        self.services = services
        music = services.music
        reminders = services.reminders
        keepAwake = services.keepAwake
        self.collapse = collapse
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(NotchModel.leftTabs, id: \.self) { pill($0) }
                Spacer()
                ForEach(NotchModel.rightTabs, id: \.self) { pill($0) }
            }
            .frame(height: model.geometry.tabRowHeight)
            .padding(.horizontal, 16)

            HStack(alignment: .firstTextBaseline) {
                Text(currentTab.rawValue).font(NotchStyle.heading)
                Spacer()
                if currentTab == .navaja { OpacityControl(isAdjusting: $model.isAdjusting) }
                if let detail { Text(detail).font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary) }
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)

            Group {
                switch currentTab {
                case .music: MusicTab(music: music)
                case .reminders: RemindersCard(reminders: reminders, model: model)
                case .shelf: ShelfView(shelf: services.shelf)
                case .mirror: MirrorTab(camera: services.mirror)
                case .energy: EnergyTab(keepAwake: keepAwake, power: keepAwake.power)
                case .network: NetworkTab(network: services.network, speed: services.speed)
                case .system: SystemTab(monitor: services.system)
                case .navaja: NavajaTab(history: services.history, actions: services.actions, close: collapse)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 9)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .environment(\.notchOpacity, opacity)
    }

    /// A la derecha del nombre de la sección, lo que no cabe en ella.
    private var detail: String? {
        switch currentTab {
        case .music: music.track?.player.name
        case .reminders: RemindersCard.detail(reminders)
        case .energy: keepAwake.isActive ? "Mac despierto, \(keepAwake.remainingText)\(keepAwake.isLidMode ? ", con tapa cerrada" : "")" : nil
        default: nil
        }
    }

    /// La de Energía se rellena (taza llena) mientras el Mac está despierto.
    private func pill(_ tab: NotchModel.Tab) -> some View {
        let symbol = tab == .energy && keepAwake.isActive ? "cup.and.saucer.fill" : tab.symbol
        let help = tab == .energy && keepAwake.isActive ? "Energía · Mac despierto, \(keepAwake.remainingText)" : tab.rawValue
        return TabPill(symbol: symbol, help: help, isSelected: currentTab == tab) { model.tab = tab }
    }

    private var currentTab: NotchModel.Tab {
        model.isDropTargeted ? .shelf : model.tab
    }
}
