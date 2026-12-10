import AppKit
import SwiftUI

final class CallPopupController {
    static let shared = CallPopupController()
    private var panel: NSPanel?

    func show(appName: String, onStart: @escaping () -> Void, onIgnore: @escaping () -> Void) {
        DispatchQueue.main.async {
            self.dismiss()

            let content = CallPopupView(
                appName: appName,
                onStart: { [weak self] in
                    self?.dismiss()
                    onStart()
                },
                onIgnore: { [weak self] in
                    self?.dismiss()
                    onIgnore()
                }
            )
            let hosting = NSHostingView(rootView: content)
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 340, height: 150),
                styleMask: [.titled, .nonactivatingPanel, .utilityWindow],
                backing: .buffered,
                defer: false
            )
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.isMovableByWindowBackground = true
            panel.level = .floating
            panel.contentView = hosting
            panel.isReleasedWhenClosed = false

            if let screen = NSScreen.main {
                let frame = screen.visibleFrame
                panel.setFrameOrigin(NSPoint(x: frame.maxX - 360, y: frame.maxY - 190))
            } else {
                panel.center()
            }

            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            self.panel = panel
        }
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private struct CallPopupView: View {
    let appName: String
    let onStart: () -> Void
    let onIgnore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Llamada detectada")
                .font(.headline)
            Text("Se detectó actividad en \(appName). ¿Quieres grabar y transcribir esta llamada?")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Ignorar", action: onIgnore)
                Button("Grabar", action: onStart)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 340)
    }
}
