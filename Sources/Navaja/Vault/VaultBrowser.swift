import SwiftUI

/// Buscador, lista y ficha (o formulario) de la bóveda abierta.
struct VaultBrowser: View {
    @ObservedObject var session: VaultSession

    /// A dónde se quería ir con una ficha a medias, mientras se pregunta qué hacer con ella.
    private enum Destination: Equatable {
        case entry(VaultEntry.ID)
        case newEntry
    }

    @State private var query = ""
    @State private var selectedID: VaultEntry.ID?
    @State private var pending: Destination?
    @FocusState private var searchFocused: Bool

    private var filtered: [VaultEntry] {
        let tokens = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return session.entries.filter { $0.matches(tokens) }
    }

    private var selected: VaultEntry? {
        let items = filtered
        return items.first { $0.id == selectedID } ?? items.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .medium)).foregroundStyle(.secondary)
                TextField("Buscar en la bóveda (título, enlace, usuario, notas)", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($searchFocused)
                    .onKeyPress(.downArrow) { move(1) }
                    .onKeyPress(.upArrow) { move(-1) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider().opacity(0.6)
            HStack(spacing: 0) {
                list.frame(width: 260)
                Divider().opacity(0.6)
                rightPane.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider().opacity(0.6)
            VaultFooter(session: session, onNew: { leaveDraft(for: .newEntry) })
        }
        .onAppear { searchFocused = session.draft == nil }
        .confirmationDialog(
            "Tienes cambios sin guardar en «\(draftTitle)»",
            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
            presenting: pending
        ) { destination in
            if canSaveDraft {
                Button("Guardar") {
                    if let draft = session.draft, session.save(draft.entry) { go(to: destination) }
                }
            }
            Button("Descartar", role: .destructive) { go(to: destination) }
            Button("Seguir editando", role: .cancel) {}
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 1) {
                ForEach(filtered) { entry in
                    VaultRow(entry: entry, isSelected: entry.id == selected?.id)
                        .pressable(isSelected: entry.id == selected?.id) { leaveDraft(for: .entry(entry.id)) }
                }
            }
            .padding(6)
        }
        .overlay {
            if filtered.isEmpty {
                Text(session.entries.isEmpty ? "Sin fichas todavía" : "Nada coincide con «\(query)»")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
        }
    }

    @ViewBuilder
    private var rightPane: some View {
        if let draft = session.draft {
            VaultEntryForm(entry: Binding(
                get: { session.draft?.entry ?? draft.entry },
                set: { session.draft?.entry = $0 }
            ), isNew: draft.isNew, onSave: { saved in
                if session.save(saved) { go(to: .entry(saved.id)) }
            }, onCancel: { session.draft = nil })
            .id(draft.entry.id)
        } else if let entry = selected {
            VaultDetailView(entry: entry, onEdit: {
                session.draft = VaultDraft(entry, isNew: false)
            }, onDelete: {
                if session.delete(entry) { selectedID = nil }
            })
            .id(entry.id)
        } else {
            nothingSelected
        }
    }

    private var nothingSelected: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.open").font(.system(size: 28)).foregroundStyle(.tertiary).accessibilityHidden(true)
            if session.entries.isEmpty {
                Text("Guarda aquí contraseñas, enlaces y notas.\nTodo va cifrado, no solo la contraseña.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Crear la primera ficha") { leaveDraft(for: .newEntry) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Ficha a medias

    private var draftTitle: String {
        let title = session.draft?.entry.title ?? ""
        return title.isEmpty ? "Sin título" : title
    }

    /// Sin título no se puede guardar, igual que en el formulario.
    private var canSaveDraft: Bool {
        !(session.draft?.entry.title ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Con cambios sin guardar, pregunta antes de irse.
    private func leaveDraft(for destination: Destination) {
        if session.draft?.hasChanges == true {
            pending = destination
        } else {
            go(to: destination)
        }
    }

    private func go(to destination: Destination) {
        pending = nil
        switch destination {
        case let .entry(id):
            session.draft = nil
            selectedID = id
        case .newEntry:
            session.draft = VaultDraft(.empty(), isNew: true)
        }
    }

    private func move(_ step: Int) -> KeyPress.Result {
        let items = filtered
        guard !items.isEmpty else { return .handled }
        let current = items.firstIndex { $0.id == selected?.id } ?? 0
        leaveDraft(for: .entry(items[min(max(current + step, 0), items.count - 1)].id))
        return .handled
    }
}
