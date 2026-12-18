import AppKit

/// Owns the menu bar icon, its menu and the once-a-second timer.
public final class StatusItemController: NSObject, NSMenuDelegate {
    public let controller: AwakeController

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let panel: PanelView
    private var timer: Timer?
    private var activity: NSObjectProtocol?

    public init(defaults: UserDefaults = .standard, backend: PowerBackend = IOKitPowerBackend()) {
        controller = AwakeController(settings: .load(from: defaults), backend: backend, prober: NetworkProber())
        panel = PanelView(controller: controller)
        super.init()

        let panelItem = NSMenuItem()
        panelItem.view = panel
        menu.addItem(panelItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Macoffee", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.delegate = self

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        controller.onSettingsChange = { $0.save(to: defaults) }
        controller.onChange = { [weak self] in self?.stateChanged() }
        stateChanged()
    }

    /// Left click opens the menu; right click or Option-click toggles directly.
    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.option) == true {
            controller.toggle()
        } else {
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
        }
    }

    public func menuDidClose(_ menu: NSMenu) {
        statusItem.menu = nil
    }

    private func stateChanged() {
        let active = controller.isActive
        if let button = statusItem.button {
            let image = NSImage(
                systemSymbolName: active ? "cup.and.saucer.fill" : "cup.and.saucer",
                accessibilityDescription: active ? "Macoffee: on" : "Macoffee: off")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Macoffee — \(controller.statusText)"
        }
        panel.refresh()

        if active, timer == nil {
            // .common keeps the countdown moving while the menu is open.
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.controller.tick() }
            timer.tolerance = 0.2
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
            // Without this, App Nap can hold the timer back for a background-only app.
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Macoffee countdown")
        } else if !active, timer != nil {
            timer?.invalidate()
            timer = nil
            activity.map(ProcessInfo.processInfo.endActivity)
            activity = nil
        }
    }
}
