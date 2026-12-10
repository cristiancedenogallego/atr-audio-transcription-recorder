import AVFoundation
import Foundation

enum Transcriber {
    /// Mixes down mic + system audio (whichever exist) into a single 16kHz mono WAV for Whisper.
    static func mixDown(micURL: URL?, systemURL: URL?, outputWAV: URL) throws {
        let engine = AVAudioEngine()
        let mixer = AVAudioMixerNode()
        engine.attach(mixer)

        let candidates = [micURL, systemURL].compactMap { $0 }
        var players: [AVAudioPlayerNode] = []
        var files: [AVAudioFile] = []

        for url in candidates {
            guard FileManager.default.fileExists(atPath: url.path),
                  let file = try? AVAudioFile(forReading: url),
                  file.length > 0 else { continue }
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: mixer, format: file.processingFormat)
            players.append(player)
            files.append(file)
        }

        guard !players.isEmpty else {
            throw RecorderError.engineError("No hay audio grabado para procesar")
        }

        let targetFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!

        engine.connect(mixer, to: engine.mainMixerNode, format: nil)
        engine.connect(engine.mainMixerNode, to: engine.outputNode, format: nil)

        try engine.enableManualRenderingMode(.offline, format: targetFormat, maximumFrameCount: 4096)

        let outFile = try AVAudioFile(forWriting: outputWAV, settings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ])

        for (player, file) in zip(players, files) {
            player.scheduleFile(file, at: nil, completionHandler: nil)
        }

        try engine.start()
        for player in players { player.play() }

        let longestSeconds = files.map { Double($0.length) / $0.processingFormat.sampleRate }.max() ?? 0
        let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: engine.manualRenderingMaximumFrameCount)!

        var renderedFrames: AVAudioFramePosition = 0
        let targetFrames = AVAudioFramePosition(longestSeconds * 16000) + 16000 // small tail buffer

        while renderedFrames < targetFrames {
            let status = try engine.renderOffline(engine.manualRenderingMaximumFrameCount, to: buffer)
            switch status {
            case .success:
                try outFile.write(from: buffer)
                renderedFrames += AVAudioFramePosition(buffer.frameLength)
            case .insufficientDataFromInputNode:
                continue
            case .cannotDoInCurrentContext:
                continue
            case .error:
                throw RecorderError.engineError("Error al renderizar audio mezclado")
            @unknown default:
                renderedFrames = targetFrames
            }
        }

        engine.stop()
        for player in players { player.stop() }
    }

    /// Runs whisper-cli on the given WAV and writes a plain-text transcript to `outputTextURL`.
    static func transcribe(wavURL: URL, outputTextURL: URL) throws {
        let settings = SettingsStore.shared

        guard FileManager.default.fileExists(atPath: settings.whisperCliPath) else {
            throw RecorderError.engineError("No se encontró whisper-cli en \(settings.whisperCliPath). Instálalo con: brew install whisper-cpp")
        }
        guard FileManager.default.fileExists(atPath: settings.whisperModelPath) else {
            throw RecorderError.engineError("No se encontró el modelo Whisper en \(settings.whisperModelPath)")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: settings.whisperCliPath)

        var args = [
            "-m", settings.whisperModelPath,
            "-f", wavURL.path,
            "-nt",
            "-otxt",
            "-of", outputTextURL.deletingPathExtension().path
        ]
        if settings.language != "auto" {
            args += ["-l", settings.language]
        } else {
            args += ["-l", "auto"]
        }
        process.arguments = args

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let msg = String(data: data, encoding: .utf8) ?? "error desconocido"
            throw RecorderError.engineError("whisper-cli falló: \(msg)")
        }
    }
}
