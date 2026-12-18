import Foundation
import IOKit.pwr_mgt

/// The system calls that actually hold the Mac awake.
public protocol PowerBackend: AnyObject {
    func setSystemAwake(_ on: Bool)
    func setDisplayAwake(_ on: Bool)
    /// Turns the display on once, as if the user had touched the Mac.
    func pulseDisplay()
}

/// Holds IOKit power assertions. Nothing in the system settings is changed:
/// releasing the assertions (or the process ending) restores normal sleep.
public final class IOKitPowerBackend: PowerBackend {
    public static let systemReason = "Macoffee: keeping the Mac awake"
    public static let displayReason = "Macoffee: keeping the display on"
    public static let pulseReason = "Macoffee: waking the display"

    private var systemIDs: [IOPMAssertionID] = []
    private var displayID: IOPMAssertionID?
    private var activityID = IOPMAssertionID(0)

    public init() {}

    deinit {
        setSystemAwake(false)
        setDisplayAwake(false)
    }

    public func setSystemAwake(_ on: Bool) {
        if on {
            guard systemIDs.isEmpty else { return }
            // Idle sleep, plus sleep that would otherwise still happen on AC power.
            systemIDs = ["PreventUserIdleSystemSleep", "PreventSystemSleep"].compactMap {
                create($0, Self.systemReason)
            }
        } else {
            systemIDs.forEach { IOPMAssertionRelease($0) }
            systemIDs = []
        }
    }

    public func setDisplayAwake(_ on: Bool) {
        if on {
            guard displayID == nil else { return }
            displayID = create("PreventUserIdleDisplaySleep", Self.displayReason)
        } else {
            if let id = displayID { IOPMAssertionRelease(id) }
            displayID = nil
            if activityID != 0 { IOPMAssertionRelease(activityID) }
            activityID = 0
        }
    }

    public func pulseDisplay() {
        IOPMAssertionDeclareUserActivity(Self.pulseReason as CFString, kIOPMUserActiveLocal, &activityID)
    }

    private func create(_ type: String, _ reason: String) -> IOPMAssertionID? {
        var id = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &id)
        return result == kIOReturnSuccess ? id : nil
    }
}
