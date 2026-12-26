import SwiftUI

/// La bóveda: la pantalla de bloqueo o, abierta, el buscador.
struct VaultView: View {
    @ObservedObject var session: VaultSession

    var body: some View {
        Group {
            if session.state == .unlocked {
                VaultBrowser(session: session)
            } else {
                VaultUnlockView(session: session)
            }
        }
        .frame(minWidth: 640, minHeight: 400)
        .background(VisualEffectBackground())
    }
}
