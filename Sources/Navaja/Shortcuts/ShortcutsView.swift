import SwiftUI

/// Los atajos de la app, nil mientras se leen. Llegan con el panel ya abierto, sin perder lo escrito en el buscador.
@MainActor
final class ShortcutsList: ObservableObject {
    @Published var shortcuts: [MenuShortcut]?
}

struct ShortcutsView: View {
    let appName: String
    let appIcon: NSImage?
    @ObservedObject var list: ShortcutsList

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var groups: [(menu: String, items: [MenuShortcut])] {
        let visible = (list.shortcuts ?? []).filter {
            query.isEmpty || $0.title.localizedStandardContains(query) || $0.menu.localizedStandardContains(query)
        }
        var order: [String] = []
        var byMenu: [String: [MenuShortcut]] = [:]
        for shortcut in visible {
            if byMenu[shortcut.menu] == nil { order.append(shortcut.menu) }
            byMenu[shortcut.menu, default: []].append(shortcut)
        }
        return order.map { ($0, byMenu[$0] ?? []) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .frame(minWidth: 460, minHeight: 420)
        .background(VisualEffectBackground())
        .onAppear { searchFocused = true }
    }

    private var header: some View {
        HStack(spacing: 10) {
            if let appIcon {
                Image(nsImage: appIcon).resizable().frame(width: 28, height: 28)
            }
            TextField("Atajos de \(appName)", text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($searchFocused)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var content: some View {
        if list.shortcuts == nil {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if groups.isEmpty {
            Text(list.shortcuts?.isEmpty == true ? "Esta app no expone atajos en su menú" : "Sin resultados")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                ForEach(groups, id: \.menu) { group in
                    Section(group.menu) {
                        ForEach(group.items) { shortcut in
                            HStack {
                                Text(shortcut.title).lineLimit(1)
                                Spacer()
                                Text(shortcut.keys)
                                    .font(.system(.body, design: .rounded).weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
        }
    }
}
