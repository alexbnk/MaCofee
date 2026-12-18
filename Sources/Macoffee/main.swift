import AppKit
import MacoffeeKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var status: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = StatusItemController()
        // `Macoffee --on` starts already switched on (handy for scripts and login items).
        if CommandLine.arguments.contains("--on") { status?.controller.start() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        status?.controller.stop()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
