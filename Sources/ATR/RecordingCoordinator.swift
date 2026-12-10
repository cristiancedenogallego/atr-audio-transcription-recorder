import AppKit
import UserNotifications

final class RecordingCoordinator: CallDetectorDelegate {
    private let detector = CallDetector()
    private let recorder = AudioRecorder()
    private var currentSource: CallSource?
    private var sessionDir: URL?
    private var startedAt: Date?

    var onStateChange: (() -> Void)?

    var isRecording: Bool { recorder.isRecording }
    var currentSourceName: String? { currentSource?.displayName }

    func start() {
        detector.delegate = self
        detector.start()
    }

    func callDetector(_ detector: CallDetector, didDetectCallStart source: CallSource) {
        guard !recorder.isRecording else { return }
        CallPopupController.shared.show(
            appName: source.displayName,
            onStart: { [weak self] in
                self?.beginRecording(source: source)
            },
            onIgnore: {}
        )
    }

    func callDetector(_ detector: CallDetector, didDetectCallEnd source: CallSource) {
        guard recorder.isRecording, currentSource?.id == source.id else { return }
        finishRecording()
    }

    func manualStart(appName: String = "Manual") {
        guard !recorder.isRecording else { return }
        beginRecording(source: CallSource(id: "manual", displayName: appName))
    }

    func manualStop() {
        guard recorder.isRecording else { return }
        finishRecording()
    }

    private func beginRecording(source: CallSource) {
        currentSource = source
        startedAt = Date()
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ATR-\(UUID().uuidString)", isDirectory: true)
        sessionDir = tempDir

        recorder.start(sessionTempDir: tempDir, captureSystemAudio: SettingsStore.shared.captureSystemAudio) { [weak self] success in
            DispatchQueue.main.async {
                if !success {
                    self?.notify(title: "No se pudo grabar", body: "Revisa los permisos de micrófono en Ajustes del Sistema.")
                    self?.currentSource = nil
                    self?.sessionDir = nil
                } else {
                    self?.notify(title: "Grabando llamada", body: "\(source.displayName) — la transcripción se guardará al finalizar.")
                }
                self?.onStateChange?()
            }
        }
    }

    private func finishRecording() {
        guard let source = currentSource, let tempDir = sessionDir, let started = startedAt else { return }
        onStateChange?()

        recorder.stop { [weak self] micURL, systemURL in
            guard let self = self else { return }
            self.processRecording(source: source, startedAt: started, micURL: micURL, systemURL: systemURL, tempDir: tempDir)
            DispatchQueue.main.async {
                self.currentSource = nil
                self.sessionDir = nil
                self.startedAt = nil
                self.onStateChange?()
            }
        }
    }

    private func processRecording(source: CallSource, startedAt: Date, micURL: URL?, systemURL: URL?, tempDir: URL) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm"
        let safeApp = source.displayName.replacingOccurrences(of: " ", with: "")
        let baseName = "\(formatter.string(from: startedAt))_\(safeApp)"

        let outputFolder = SettingsStore.shared.outputFolder
        let textURL = outputFolder.appendingPathComponent("\(baseName).txt")
        let mixedWAV = tempDir.appendingPathComponent("mixed.wav")

        do {
            try Transcriber.mixDown(micURL: micURL, systemURL: systemURL, outputWAV: mixedWAV)
            try Transcriber.transcribe(wavURL: mixedWAV, outputTextURL: textURL)
            DispatchQueue.main.async {
                self.notify(title: "Transcripción lista", body: textURL.lastPathComponent)
            }
        } catch {
            NSLog("ATR: error procesando grabación: \(error)")
            DispatchQueue.main.async {
                self.notify(title: "Error al transcribir", body: "\(error)")
            }
        }

        try? FileManager.default.removeItem(at: tempDir)
    }

    private func notify(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        center.add(request, withCompletionHandler: nil)
    }
}
