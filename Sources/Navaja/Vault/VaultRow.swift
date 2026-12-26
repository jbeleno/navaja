import SwiftUI

/// Una ficha en la lista de la bóveda.
struct VaultRow: View {
    let entry: VaultEntry
    let isSelected: Bool

    private var subtitle: String {
        if let host = entry.host { return host }
        if !entry.username.isEmpty { return entry.username }
        return entry.password.isEmpty ? "Nota" : "Contraseña"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(entry.title.isEmpty ? "Sin título" : entry.title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6).fill(isSelected ? Color.accentColor : .clear))
        .contentShape(Rectangle())
    }
}
