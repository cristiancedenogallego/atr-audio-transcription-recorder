import AppKit
import AVFoundation

if CommandLine.arguments.contains("--test-record") {
    runMicTestAndExit()
} else if CommandLine.arguments.contains("--test-system") {
    runSystemAudioTestAndExit()
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}

func runMicTestAndExit() {
    print("ATR: prueba de grabación de 3s por micrófono…")

    AVCaptureDevice.requestAccess(for: .audio) { granted in
        guard granted else {
            print("Permiso de micrófono DENEGADO. Concédelo en Ajustes del Sistema > Privacidad > Micrófono.")
            exit(1)
        }

        let recorder = AudioRecorder()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ATRTest-\(UUID().uuidString)")

        recorder.start(sessionTempDir: tempDir, captureSystemAudio: false) { success in
            guard success else {
                print("No se pudo iniciar la grabación.")
                exit(1)
            }
            print("Grabando… habla ahora.")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                recorder.stop { micURL, _ in
                    guard let micURL = micURL else {
                        print("No se obtuvo archivo de audio.")
                        exit(1)
                    }
                    let wav = tempDir.appendingPathComponent("mixed.wav")
                    let txt = tempDir.appendingPathComponent("test.txt")
                    do {
                        try Transcriber.mixDown(micURL: micURL, systemURL: nil, outputWAV: wav)
                        try Transcriber.transcribe(wavURL: wav, outputTextURL: txt)
                        let text = try String(contentsOf: txt, encoding: .utf8)
                        print("Transcripción:\n\(text)")
                    } catch {
                        print("Error: \(error)")
                    }
                    try? FileManager.default.removeItem(at: tempDir)
                    exit(0)
                }
            }
        }
    }

    RunLoop.current.run(until: Date.distantFuture)
}

func runSystemAudioTestAndExit() {
    print("ATR: prueba de captura de audio del sistema (ScreenCaptureKit)…")

    AVCaptureDevice.requestAccess(for: .audio) { _ in
        let recorder = AudioRecorder()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ATRTestSys-\(UUID().uuidString)")

        recorder.start(sessionTempDir: tempDir, captureSystemAudio: true) { success in
            guard success else {
                print("No se pudo iniciar la grabación.")
                exit(1)
            }
            print("Grabando mic + sistema… reproduciendo audio de prueba por los parlantes en 1s.")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let say = Process()
                say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
                say.arguments = ["-v", "Monica", "Esta es una prueba de audio del sistema para ATR."]
                try? say.run()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                recorder.stop { micURL, systemURL in
                    print("mic file: \(micURL?.path ?? "nil")")
                    print("system file: \(systemURL?.path ?? "nil")")
                    if let sys = systemURL {
                        let exists = FileManager.default.fileExists(atPath: sys.path)
                        let size = (try? FileManager.default.attributesOfItem(atPath: sys.path)[.size] as? Int) ?? nil
                        print("system file exists: \(exists), size: \(size ?? -1) bytes")
                    }
                    let wav = tempDir.appendingPathComponent("mixed.wav")
                    let txt = tempDir.appendingPathComponent("test.txt")
                    do {
                        try Transcriber.mixDown(micURL: micURL, systemURL: systemURL, outputWAV: wav)
                        try Transcriber.transcribe(wavURL: wav, outputTextURL: txt)
                        let text = try String(contentsOf: txt, encoding: .utf8)
                        print("Transcripción combinada:\n\(text)")
                    } catch {
                        print("Error: \(error)")
                    }
                    try? FileManager.default.removeItem(at: tempDir)
                    exit(0)
                }
            }
        }
    }

    RunLoop.current.run(until: Date.distantFuture)
}
