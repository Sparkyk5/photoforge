import SwiftUI
import AppKit

@main
struct PhotoForgeSetupApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = InstallerModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
        }
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            if let window = NSApp.windows.first {
                window.title = "PhotoForge Setup"
                window.isReleasedWhenClosed = false
                window.styleMask.insert(.resizable)
                window.contentMinSize = NSSize(width: 760, height: 520)
                window.setContentSize(NSSize(width: 820, height: 560))
                window.center()
            }
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}
