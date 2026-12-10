import AppKit

final class StatusBarController {
    private let statusItem: NSStatusItem
    private let coordinator: RecordingCoordinator
    private var settingsWindowController: SettingsWindowController?

    init(coordinator: RecordingCoordinator) {
        self.coordinator = coordinator
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "mic.circle", accessibilityDescription: "ATR")
        }
        rebuildMenu()
        coordinator.onStateChange = { [weak self] in self?.rebuildMenu() }
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        if coordinator.isRecording {
            let name = coordinator.currentSourceName ?? "llamada"
            menu.addItem(NSMenuItem(title: "Grabando: \(name)…", action: nil, keyEquivalent: ""))
            menu.addItem(NSMenuItem.separator())
            let stop = NSMenuItem(title: "Detener y transcribir", action: #selector(stopRecording), keyEquivalent: "")
            stop.target = self
            menu.addItem(stop)
            statusItem.button?.image = NSImage(systemSymbolName: "mic.circle.fill", accessibilityDescription: "Grabando")
        } else {
            let start = NSMenuItem(title: "Grabar ahora (manual)", action: #selector(startRecording), keyEquivalent: "")
            start.target = self
            menu.addItem(start)
            statusItem.button?.image = NSImage(systemSymbolName: "mic.circle", accessibilityDescription: "ATR")
        }

        menu.addItem(NSMenuItem.separator())

        let openFolder = NSMenuItem(title: "Abrir carpeta de transcripciones", action: #selector(openFolder), keyEquivalent: "")
        openFolder.target = self
        menu.addItem(openFolder)

        let settings = NSMenuItem(title: "Ajustes…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(NSMenuItem.separator())
        let quit = NSMenuItem(title: "Salir", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        statusItem.menu = menu
    }

    @objc private func startRecording() {
        coordinator.manualStart(appName: "Manual")
    }

    @objc private func stopRecording() {
        coordinator.manualStop()
    }

    @objc private func openFolder() {
        NSWorkspace.shared.open(SettingsStore.shared.outputFolder)
    }

    @objc private func openSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController()
        }
        settingsWindowController?.show()
    }
}
