import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {
    convenience init() {
        let view = SettingsView()
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Ajustes de ATR"
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 420, height: 420))
        self.init(window: window)
    }

    func show() {
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct SettingsView: View {
    @State private var folderPath: String = SettingsStore.shared.outputFolder.path
    @State private var language: String = SettingsStore.shared.language
    @State private var captureSystemAudio: Bool = SettingsStore.shared.captureSystemAudio
    @State private var watchZoom: Bool = SettingsStore.shared.watchZoom
    @State private var watchTeams: Bool = SettingsStore.shared.watchTeams
    @State private var watchSlack: Bool = SettingsStore.shared.watchSlack
    @State private var watchFaceTime: Bool = SettingsStore.shared.watchFaceTime
    @State private var watchMeet: Bool = SettingsStore.shared.watchMeet

    private let languages = [("auto", "Automático"), ("es", "Español"), ("en", "Inglés")]

    var body: some View {
        Form {
            Section("Carpeta de transcripciones") {
                HStack {
                    Text(folderPath)
                        .lineLimit(1)
                        .truncationMode(.head)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Elegir…") { chooseFolder() }
                }
            }

            Section("Transcripción") {
                Picker("Idioma", selection: $language) {
                    ForEach(languages, id: \.0) { code, name in
                        Text(name).tag(code)
                    }
                }
                .onChange(of: language) { SettingsStore.shared.language = $0 }

                Toggle("Capturar también audio del sistema (la otra persona)", isOn: $captureSystemAudio)
                    .onChange(of: captureSystemAudio) { SettingsStore.shared.captureSystemAudio = $0 }
                Text("Requiere permiso de Grabación de pantalla en Ajustes del Sistema.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Detectar llamadas en") {
                Toggle("Zoom", isOn: $watchZoom).onChange(of: watchZoom) { SettingsStore.shared.watchZoom = $0 }
                Toggle("Microsoft Teams", isOn: $watchTeams).onChange(of: watchTeams) { SettingsStore.shared.watchTeams = $0 }
                Toggle("Slack", isOn: $watchSlack).onChange(of: watchSlack) { SettingsStore.shared.watchSlack = $0 }
                Toggle("FaceTime", isOn: $watchFaceTime).onChange(of: watchFaceTime) { SettingsStore.shared.watchFaceTime = $0 }
                Toggle("Google Meet (Chrome/Safari)", isOn: $watchMeet).onChange(of: watchMeet) { SettingsStore.shared.watchMeet = $0 }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Elegir carpeta"
        if panel.runModal() == .OK, let url = panel.url {
            SettingsStore.shared.outputFolder = url
            folderPath = url.path
        }
    }
}
