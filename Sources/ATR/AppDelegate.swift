import AppKit
import UserNotifications
import AVFoundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?
    private let coordinator = RecordingCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        requestPermissions()
        statusBarController = StatusBarController(coordinator: coordinator)
        coordinator.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func requestPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        AVCaptureDevice.requestAccess(for: .audio) { granted in
            if !granted {
                NSLog("ATR: permiso de micrófono denegado")
            }
        }

        // Prompts for Screen Recording permission (needed to capture system/other-party audio).
        CGRequestScreenCaptureAccess()
    }
}
