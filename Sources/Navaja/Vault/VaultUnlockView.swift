import SwiftUI

/// Pantalla de bloqueo: crear la contraseña maestra la primera vez,
/// o abrir con contraseña / Touch ID.
struct VaultUnlockView: View {
    @ObservedObject var session: VaultSession

    @State private var password = ""
    @State private var confirmation = ""
    @State private var isWorking = false
    @FocusState private var focused: Bool

    private static let minimumLength = 10

    private var isSetup: Bool { session.state == .needsSetup }

    var body: some View {
        if session.state == .unreadable {
            VaultUnreadableView(session: session)
        } else {
            unlock
        }
    }

    private var unlock: some View {
        VStack(spacing: 14) {
            Image(systemName: isSetup ? "lock.shield" : "lock.fill")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title3.weight(.semibold))
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)

            VStack(spacing: 8) {
                SecureField(isSetup ? "Contraseña maestra (mínimo \(Self.minimumLength))" : "Contraseña maestra", text: $password)
                    .focused($focused)
                    .onSubmit(submit)
                if isSetup {
                    SecureField("Repítela", text: $confirmation)
                        .onSubmit(submit)
                }
            }
            .textFieldStyle(.roundedBorder)
            .frame(width: 280)

            if let error = session.lastError {
                Text(error).font(.callout).foregroundStyle(.red)
            } else if let setupHint {
                Text(setupHint).font(.callout).foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                if !isSetup && session.canUseBiometrics {
                    Button {
                        Task { await session.unlockWithBiometrics() }
                    } label: {
                        Label("Touch ID", systemImage: "touchid")
                    }
                }
                Button(isSetup ? "Crear bóveda" : "Abrir", action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSubmit)
            }
            if isWorking { ProgressView().controlSize(.small) }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { focused = true }
    }

    private var title: String {
        if isSetup { return "Crea tu bóveda" }
        return session.restoresFromICloud ? "Restaurar desde iCloud" : "Bóveda bloqueada"
    }

    private var subtitle: String {
        if isSetup {
            return "Elige una contraseña maestra. Cifra todo lo que guardes aquí. Si la olvidas, no hay forma de recuperar los datos: ni yo ni nadie."
        }
        if session.restoresFromICloud {
            return "Hay una copia en iCloud Drive. Ábrela con la contraseña maestra que usaste al crearla."
        }
        return "Ábrela con Touch ID o con tu contraseña maestra."
    }

    private var canSubmit: Bool {
        guard !isWorking else { return false }
        if isSetup { return password.count >= Self.minimumLength && password == confirmation }
        return !password.isEmpty
    }

    /// Por qué no se puede crear todavía.
    private var setupHint: String? {
        guard isSetup, !password.isEmpty else { return nil }
        let missing = Self.minimumLength - password.count
        if missing > 0 { return missing == 1 ? "Falta 1 carácter" : "Faltan \(missing) caracteres" }
        return confirmation.isEmpty || confirmation == password ? nil : "Las dos no coinciden"
    }

    private func submit() {
        guard canSubmit else { return }
        isWorking = true
        Task {
            if isSetup {
                await session.create(password: password)
            } else {
                await session.unlock(password: password)
            }
            isWorking = false
            password = ""
            confirmation = ""
        }
    }
}
