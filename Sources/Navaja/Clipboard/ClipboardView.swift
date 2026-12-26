import SwiftUI

/// Buscador y filtros arriba, lista a la izquierda y el elemento completo a
/// la derecha. Todo se hace sin soltar el teclado; las teclas están en
/// `shortcuts` y en el pie.
struct ClipboardView: View {
    @StateObject private var browser: ClipboardBrowser
    @ObservedObject private var history: ClipboardHistory
    let onPick: (_ item: ClipItem, _ paste: Bool) -> Void

    @FocusState private var searchFocused: Bool
    /// Al bajar con el teclado, la lista se mueve bajo un ratón quieto: eso no es elegir.
    @State private var lastMouse = NSEvent.mouseLocation

    init(browser: ClipboardBrowser, onPick: @escaping (_ item: ClipItem, _ paste: Bool) -> Void) {
        _browser = StateObject(wrappedValue: browser)
        history = browser.history
        self.onPick = onPick
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            filters
            Divider().opacity(0.6)
            if history.access != .allowed { ClipAccessNotice(access: history.access) }
            if let selected = browser.selected {
                HStack(spacing: 0) {
                    list.frame(width: 340)
                    Divider().opacity(0.6)
                    ClipPreview(item: selected, store: history.store, tokens: browser.tokens)
                }
            } else {
                emptyState
            }
            Divider().opacity(0.6)
            ClipboardFooter(browser: browser, history: history)
        }
        .frame(minWidth: 640, minHeight: 360)
        .background(VisualEffectBackground())
        .background(shortcuts)
        .onAppear { searchFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Buscar en el portapapeles, también dentro de las imágenes", text: $browser.query)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .focused($searchFocused)
                .onSubmit { pickSelected() }
                .onKeyPress(.downArrow) { browser.move(1); return .handled }
                .onKeyPress(.upArrow) { browser.move(-1); return .handled }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var filters: some View {
        Picker("Filtro", selection: $browser.filter) {
            ForEach(ClipFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help("⌃⇥ pasa al siguiente")
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(Array(browser.results.enumerated()), id: \.element.id) { position, item in
                        let isSelected = item.id == browser.selectedID
                        ClipRow(item: item, store: history.store, tokens: browser.tokens, isSelected: isSelected,
                                shortcut: position < 9 ? position + 1 : nil)
                            .id(item.id)
                            .pressable(isSelected: isSelected) { onPick(item, NSEvent.modifierFlags.contains(.option)) }
                            .accessibilityAction(named: item.isPinned ? "Dejar de fijar" : "Fijar") { history.togglePin(item) }
                            .accessibilityAction(named: "Borrar del historial") { history.remove(item) }
                            .onHover { if $0 { hover(item) } }
                            .contextMenu {
                                Button("Copiar") { onPick(item, false) }
                                Button("Pegar") { onPick(item, true) }
                                if item.recognizedText?.isEmpty == false {
                                    Button("Copiar el texto de la imagen") { history.copyRecognizedText(of: item) }
                                }
                                Divider()
                                Button(item.isPinned ? "Dejar de fijar" : "Fijar") { history.togglePin(item) }
                                Button("Borrar del historial") { history.remove(item) }
                            }
                    }
                }
                .padding(6)
            }
            .onChange(of: browser.selectedID) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: emptySymbol)
                .font(.system(size: 24))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(emptyText)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptySymbol: String {
        if !browser.query.isEmpty { return "magnifyingglass" }
        return browser.filter == .pinned ? "pin" : "doc.on.clipboard"
    }

    private var emptyText: String {
        if !browser.query.isEmpty {
            let place = browser.filter == .all ? "" : " en \(browser.filter.rawValue)"
            return "Nada coincide con «\(browser.query)»\(place)"
        }
        switch browser.filter {
        case .all: return "Copia algo y aparecerá aquí"
        case .pinned: return "Fija con ⌘P lo que pegas a menudo:\nse queda aquí, siempre en el mismo orden"
        case .text, .links, .images: return "Aún no hay nada de este tipo"
        }
    }

    /// Botones que no se ven: así las teclas valen también con el cursor en el buscador.
    private var shortcuts: some View {
        ZStack {
            Button("Pegar") { pickSelected(paste: true) }.keyboardShortcut(.return, modifiers: .option)
            Button("Fijar") { browser.togglePin() }.keyboardShortcut("p")
            Button("Borrar") { browser.removeSelected() }.keyboardShortcut(.backspace)
            Button("Deshacer") { browser.undoRemove() }.keyboardShortcut("z").disabled(!history.canUndo)
            Button("Filtro siguiente") { browser.nextFilter(1) }.keyboardShortcut(.tab, modifiers: .control)
            Button("Filtro anterior") { browser.nextFilter(-1) }.keyboardShortcut(.tab, modifiers: [.control, .shift])
            ForEach(1..<10) { number in
                Button("\(number)") { pick(number: number) }.keyboardShortcut(KeyEquivalent(Character("\(number)")))
            }
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func hover(_ item: ClipItem) {
        let mouse = NSEvent.mouseLocation
        defer { lastMouse = mouse }
        if mouse != lastMouse { browser.select(item) }
    }

    private func pickSelected(paste: Bool = NSEvent.modifierFlags.contains(.option)) {
        if let selected = browser.selected { onPick(selected, paste) }
    }

    private func pick(number: Int) {
        if let item = browser.item(number: number) { onPick(item, false) }
    }
}
