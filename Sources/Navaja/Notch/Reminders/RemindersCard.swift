import SwiftUI

/// Recordatorios de hoy y atrasados, y una línea para apuntar otro.
/// Clic en el círculo lo marca hecho; otra vez, mientras sigue tachado, lo devuelve.
struct RemindersCard: View {
    @ObservedObject var reminders: RemindersService
    @ObservedObject var model: NotchModel

    static let rowHeight: CGFloat = 26
    /// Las que caben enteras encima del campo; el resto, bajando.
    static let visibleRows = 4

    /// Junto al nombre de la sección: lo que se acaba de apuntar o cuántos no caben.
    static func detail(_ reminders: RemindersService) -> String? {
        let hidden = reminders.items.count - visibleRows
        return reminders.confirmation ?? (hidden > 0 ? "y \(hidden) más" : nil)
    }

    var body: some View {
        switch reminders.access {
        case .granted:
            VStack(spacing: 4) {
                if reminders.items.isEmpty {
                    NotchMessage(symbol: "checkmark.circle", text: "Nada pendiente para hoy")
                } else {
                    list
                }
                ReminderField(reminders: reminders, model: model)
            }
        case .unknown:
            NotchMessage(symbol: "checklist", text: "Aquí salen los de hoy y los atrasados,\ny se apuntan nuevos sin abrir Recordatorios.") {
                Button("Dejar que Navaja los vea") { reminders.requestAccess() }
            }
        case .denied:
            NotchMessage(symbol: "lock", text: "Navaja no tiene permiso para ver tus recordatorios.") {
                Button("Abrir Ajustes") { Permissions.openSettings(.reminders) }
            }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(reminders.items) { ReminderRow(item: $0) { reminders.toggle($0) } }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.never)
        .frame(height: Self.rowHeight * CGFloat(Self.visibleRows))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct ReminderRow: View {
    let item: RemindersService.Item
    let toggle: (RemindersService.Item) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { toggle(item) } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .frame(width: 26, height: RemindersCard.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .foregroundStyle(item.isDone ? AnyShapeStyle(.white) : AnyShapeStyle(NotchStyle.secondary))
            .help(item.isDone ? "Dejarlo pendiente" : "Marcar como hecho")
            .accessibilityLabel(item.isDone ? "Dejar pendiente: \(item.title)" : "Marcar como hecho: \(item.title)")
            Text(item.title)
                .font(NotchStyle.body)
                .lineLimit(1)
                .strikethrough(item.isDone)
                .opacity(item.isDone ? 0.7 : 1)
                .help(item.title)
            Spacer(minLength: 4)
            if let due = item.due, !item.isDone {
                let isOverdue = item.isOverdue()
                Text((isOverdue ? "venció " : "") + label(for: due))
                    .font(NotchStyle.caption.monospacedDigit())
                    .foregroundStyle(isOverdue ? AnyShapeStyle(NotchStyle.alert) : AnyShapeStyle(NotchStyle.secondary))
                    .fixedSize()
            }
        }
        .frame(height: RemindersCard.rowHeight)
    }

    private func label(for due: Date) -> String {
        guard Calendar.current.isDateInToday(due) else { return due.formatted(.dateTime.day().month(.abbreviated)) }
        return item.hasTime ? due.formatted(date: .omitted, time: .shortened) : "hoy"
    }
}

/// «llamar al banco mañana 9:30»: a la derecha se ve qué día ha entendido antes de apuntarlo.
private struct ReminderField: View {
    @ObservedObject var reminders: RemindersService
    @ObservedObject var model: NotchModel
    @FocusState private var isFocused: Bool

    private var understood: String? { ReminderPhrase(reminders.draft)?.dueText() }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(NotchStyle.secondary).accessibilityHidden(true)
            TextField("", text: $reminders.draft, prompt: Text("Apuntar: «llamar al banco mañana 9:30»").foregroundStyle(NotchStyle.secondary))
                .textFieldStyle(.plain)
                .font(NotchStyle.body)
                .focused($isFocused)
                .onSubmit {
                    reminders.addDraft()
                    isFocused = true
                }
                .accessibilityLabel("Apuntar un recordatorio")
            if let understood {
                Text(understood).font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary).fixedSize()
                Button("Apuntar") { reminders.addDraft() }.buttonStyle(ChipStyle(isSelected: true))
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .frame(height: 28)
        .background(NotchStyle.fill, in: Capsule())
        // El notch no tiene el teclado hasta que hace falta: el primer clic lo pide.
        .overlay {
            if !model.wantsKeyboard {
                Color.clear.contentShape(Capsule()).pressable { model.isWriting = true }.accessibilityHidden(true)
            }
        }
        .onChange(of: model.isWriting, initial: true) { _, isWriting in isFocused = isWriting }
        .onChange(of: isFocused) { _, focused in if !focused { model.isWriting = false } }
    }
}
