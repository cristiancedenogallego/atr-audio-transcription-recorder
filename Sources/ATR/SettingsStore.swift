import Foundation

final class SettingsStore {
    static let shared = SettingsStore()
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let outputFolder = "outputFolderPath"
        static let language = "whisperLanguage"
        static let watchZoom = "watchZoom"
        static let watchTeams = "watchTeams"
        static let watchSlack = "watchSlack"
        static let watchFaceTime = "watchFaceTime"
        static let watchMeet = "watchMeet"
        static let captureSystemAudio = "captureSystemAudio"
        static let whisperCliPath = "whisperCliPath"
        static let whisperModelPath = "whisperModelPath"
    }

    var outputFolder: URL {
        get {
            if let path = defaults.string(forKey: Keys.outputFolder) {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            let fallback = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                .appendingPathComponent("Transcripciones Llamadas", isDirectory: true)
            try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
            defaults.set(fallback.path, forKey: Keys.outputFolder)
            return fallback
        }
        set {
            try? FileManager.default.createDirectory(at: newValue, withIntermediateDirectories: true)
            defaults.set(newValue.path, forKey: Keys.outputFolder)
        }
    }

    var language: String {
        get { defaults.string(forKey: Keys.language) ?? "auto" }
        set { defaults.set(newValue, forKey: Keys.language) }
    }

    var watchZoom: Bool {
        get { defaults.object(forKey: Keys.watchZoom) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.watchZoom) }
    }
    var watchTeams: Bool {
        get { defaults.object(forKey: Keys.watchTeams) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.watchTeams) }
    }
    var watchSlack: Bool {
        get { defaults.object(forKey: Keys.watchSlack) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.watchSlack) }
    }
    var watchFaceTime: Bool {
        get { defaults.object(forKey: Keys.watchFaceTime) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.watchFaceTime) }
    }
    var watchMeet: Bool {
        get { defaults.object(forKey: Keys.watchMeet) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.watchMeet) }
    }

    var captureSystemAudio: Bool {
        get { defaults.object(forKey: Keys.captureSystemAudio) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.captureSystemAudio) }
    }

    var whisperCliPath: String {
        get { defaults.string(forKey: Keys.whisperCliPath) ?? "/opt/homebrew/bin/whisper-cli" }
        set { defaults.set(newValue, forKey: Keys.whisperCliPath) }
    }

    var whisperModelPath: String {
        get {
            defaults.string(forKey: Keys.whisperModelPath)
                ?? (NSHomeDirectory() + "/Library/Application Support/ATR/models/ggml-base.bin")
        }
        set { defaults.set(newValue, forKey: Keys.whisperModelPath) }
    }
}
