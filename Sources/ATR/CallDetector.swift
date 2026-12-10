import AppKit

struct CallSource: Hashable {
    let id: String
    let displayName: String
}

protocol CallDetectorDelegate: AnyObject {
    func callDetector(_ detector: CallDetector, didDetectCallStart source: CallSource)
    func callDetector(_ detector: CallDetector, didDetectCallEnd source: CallSource)
}

final class CallDetector {
    weak var delegate: CallDetectorDelegate?
    private var activeSources: Set<String> = []
    private var meetTimer: Timer?

    private struct AppTarget {
        let bundleId: String
        let name: String
        let isEnabled: () -> Bool
    }

    private let appTargets: [AppTarget] = [
        AppTarget(bundleId: "us.zoom.xos", name: "Zoom", isEnabled: { SettingsStore.shared.watchZoom }),
        AppTarget(bundleId: "com.microsoft.teams2", name: "Microsoft Teams", isEnabled: { SettingsStore.shared.watchTeams }),
        AppTarget(bundleId: "com.microsoft.teams", name: "Microsoft Teams", isEnabled: { SettingsStore.shared.watchTeams }),
        AppTarget(bundleId: "com.tinyspeck.slackmacgap", name: "Slack", isEnabled: { SettingsStore.shared.watchSlack }),
        AppTarget(bundleId: "com.apple.FaceTime", name: "FaceTime", isEnabled: { SettingsStore.shared.watchFaceTime }),
    ]

    func start() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(appLaunched(_:)), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        nc.addObserver(self, selector: #selector(appTerminated(_:)), name: NSWorkspace.didTerminateApplicationNotification, object: nil)

        for running in NSWorkspace.shared.runningApplications {
            handleRunningApp(running)
        }

        meetTimer = Timer.scheduledTimer(withTimeInterval: 6, repeats: true) { [weak self] _ in
            self?.pollBrowserForMeet()
        }
    }

    func stop() {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        meetTimer?.invalidate()
        meetTimer = nil
    }

    @objc private func appLaunched(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        handleRunningApp(app)
    }

    @objc private func appTerminated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bundleId = app.bundleIdentifier else { return }
        guard activeSources.contains(bundleId) else { return }
        activeSources.remove(bundleId)
        let name = appTargets.first(where: { $0.bundleId == bundleId })?.name ?? bundleId
        delegate?.callDetector(self, didDetectCallEnd: CallSource(id: bundleId, displayName: name))
    }

    private func handleRunningApp(_ app: NSRunningApplication) {
        guard let bundleId = app.bundleIdentifier else { return }
        guard let target = appTargets.first(where: { $0.bundleId == bundleId }) else { return }
        guard target.isEnabled() else { return }
        guard !activeSources.contains(bundleId) else { return }
        activeSources.insert(bundleId)
        delegate?.callDetector(self, didDetectCallStart: CallSource(id: bundleId, displayName: target.name))
    }

    private func pollBrowserForMeet() {
        guard SettingsStore.shared.watchMeet else { return }
        let running = NSWorkspace.shared.runningApplications
        let chromeRunning = running.contains { $0.bundleIdentifier == "com.google.Chrome" }
        let safariRunning = running.contains { $0.bundleIdentifier == "com.apple.Safari" }

        var foundURL: String?

        if chromeRunning {
            foundURL = AppleScriptRunner.run(script: """
                tell application "Google Chrome"
                    if (count of windows) = 0 then return ""
                    try
                        return URL of active tab of front window
                    on error
                        return ""
                    end try
                end tell
                """)
        }
        if (foundURL == nil || foundURL == "") && safariRunning {
            foundURL = AppleScriptRunner.run(script: """
                tell application "Safari"
                    if (count of windows) = 0 then return ""
                    try
                        return URL of front document
                    on error
                        return ""
                    end try
                end tell
                """)
        }

        let isMeet = foundURL?.contains("meet.google.com") ?? false
        let key = "meet-browser"
        if isMeet, !activeSources.contains(key) {
            activeSources.insert(key)
            delegate?.callDetector(self, didDetectCallStart: CallSource(id: key, displayName: "Google Meet"))
        } else if !isMeet, activeSources.contains(key) {
            activeSources.remove(key)
            delegate?.callDetector(self, didDetectCallEnd: CallSource(id: key, displayName: "Google Meet"))
        }
    }
}
