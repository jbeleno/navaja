import SwiftUI

/// Una sección sin nada que enseñar todavía: por qué y, si se puede, los botones que lo arreglan.
struct NotchMessage<Buttons: View>: View {
    let symbol: String
    let text: String
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 22)).foregroundStyle(NotchStyle.faint).accessibilityHidden(true)
            Text(text)
                .font(NotchStyle.body)
                .foregroundStyle(NotchStyle.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) { buttons }.buttonStyle(ChipStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension NotchMessage where Buttons == EmptyView {
    init(symbol: String, text: String) {
        self.init(symbol: symbol, text: text) {}
    }
}
