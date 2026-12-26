import AppKit
import Carbon.HIToolbox

/// Crea las herramientas (portapapeles, capturas, atajos, bóveda y notch) y las une con sus atajos y el menú.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let history = ClipboardHistory(store: ClipStore())
    private let hotkeys = HotkeyCenter()
    private lazy var clipboardPanel = ClipboardPanelController(history: history)
    private let shortcutsPanel = ShortcutsPanelController()
    private let capture = CaptureActions()
    private let vault = VaultPanelController()
    private let keepAwake = KeepAwake(power: PowerStatus())
    private lazy var notch = NotchCenter(services: NotchServices(history: history, keepAwake: keepAwake, actions: NotchActions(
        captureArea: { [weak self] in self?.capture.capture(.area) },
        captureScreen: { [weak self] in self?.capture.capture(.screen) },
        captureText: { [weak self] in self?.capture.captureTextToClipboard() },
        openClipboard: { [weak self] in self?.clipboardPanel.show() },
        openVault: { [weak self] in self?.vault.toggle() },
        pickColor: { Eyedropper.pick() }
    )))
    private var statusMenu: StatusMenu?
    private let externalBrightness = ExternalBrightness()
    private lazy var commandTrigger = CommandKeyTrigger(actions: CommandKeyTrigger.Actions(
        holdBegan: { [weak self] in self?.shortcutsPanel.showWhileHolding() },
        holdEnded: { [weak self] in self?.shortcutsPanel.hide() },
        toggle: { [weak self] in self?.shortcutsPanel.toggle() }
    ))

    func applicationDidFinishLaunching(_ notification: Notification) {
        EditMenu.install()
        history.start()
        registerHotkeys()
        statusMenu = StatusMenu(actions: StatusMenu.Actions(
            showClipboard: { [weak self] in self?.clipboardPanel.show() },
            capture: { [weak self] mode in self?.capture.capture(mode) },
            captureText: { [weak self] in self?.capture.captureTextToClipboard() },
            showShortcuts: { [weak self] in self?.shortcutsPanel.toggle() },
            showVault: { [weak self] in self?.vault.toggle() },
            lockVault: { [weak self] in self?.vault.lock() },
            clearHistory: { [weak self] in self?.clipboardPanel.confirmClear() },
            openNotch: { [weak self] in self?.notch.toggleWithKeyboard() },
            isNotchEnabled: { [weak self] in self?.notch.isEnabled ?? false },
            setNotchEnabled: { [weak self] in self?.notch.setEnabled($0) },
            mascotMenu: { [weak self] in self?.notch.mascotMenu() ?? NSMenu() }
        ), keepAwake: keepAwake)
        notch.start()
        externalBrightness.start()
        // Los avisos salen en el notch (si está apagado, como cápsula abajo).
        Toast.presenter = { [weak self] text, kind in self?.notch.present(text, kind: kind) ?? false }
        _ = Permissions.isAccessibilityTrusted(prompt: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        keepAwake.stop()
        SecretClipboard.clearNow()
    }

    /// Avisos de los monitores de producción, ver `MonitorNotice`.
    func application(_ application: NSApplication, open urls: [URL]) {
        for notice in urls.compactMap(MonitorNotice.init(url:)) {
            Toast.show(notice.text, kind: notice.kind)
        }
        urls.flatMap(MascotCommand.all(in:)).forEach(notch.perform)
    }

    private func registerHotkeys() {
        let mods = controlKey | optionKey
        hotkeys.register(keyCode: kVK_ANSI_C, modifiers: cmdKey | shiftKey) { [weak self] in self?.clipboardPanel.show() }
        // Los de Shottr: ⌘⇧1 pantalla, ⌘⇧2 área (espacio dentro del área = ventana).
        hotkeys.register(keyCode: kVK_ANSI_1, modifiers: cmdKey | shiftKey) { [weak self] in self?.capture.capture(.screen) }
        hotkeys.register(keyCode: kVK_ANSI_2, modifiers: cmdKey | shiftKey) { [weak self] in self?.capture.capture(.area) }
        hotkeys.register(keyCode: kVK_ANSI_T, modifiers: mods) { [weak self] in self?.capture.captureTextToClipboard() }
        hotkeys.register(keyCode: kVK_ANSI_P, modifiers: mods) { [weak self] in self?.vault.toggle() }
        hotkeys.register(keyCode: kVK_ANSI_C, modifiers: mods) { Eyedropper.pick() }
        hotkeys.register(keyCode: kVK_ANSI_N, modifiers: mods) { [weak self] in self?.notch.toggleWithKeyboard() }
        commandTrigger.start()
    }
}
