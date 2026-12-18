import Foundation

/// What happens to the displays while the Mac is being kept awake.
public enum DisplayMode: Int, CaseIterable {
    case keepOn = 0
    case allowSleep = 1
    case wakePeriodically = 2
}

/// Maps the duration slider to a time span: 15-minute steps up to 24 hours,
/// and the last stop means "until turned off".
public enum DurationScale {
    public static let stepMinutes = 15
    public static let maxMinutes = 24 * 60
    public static let infiniteIndex = maxMinutes / stepMinutes

    /// `nil` means no time limit.
    public static func duration(at index: Int) -> TimeInterval? {
        let i = clamp(index)
        return i == infiniteIndex ? nil : TimeInterval((i + 1) * stepMinutes * 60)
    }

    public static func label(at index: Int) -> String {
        duration(at: index).map(Format.duration) ?? "Until turned off"
    }

    public static func clamp(_ index: Int) -> Int {
        min(max(index, 0), infiniteIndex)
    }
}

/// Maps the "wake the display every…" slider to an interval.
public enum WakeIntervalScale {
    public static let minutes = [1, 2, 5, 10, 15, 20, 30, 45, 60, 90, 120]
    public static let defaultIndex = 3

    public static func interval(at index: Int) -> TimeInterval {
        TimeInterval(minutes[clamp(index)] * 60)
    }

    public static func label(at index: Int) -> String {
        Format.duration(interval(at: index))
    }

    public static func clamp(_ index: Int) -> Int {
        min(max(index, 0), minutes.count - 1)
    }
}

public enum Format {
    /// "42 s", "45 min", "2 h", "2 h 30 min". Whole minutes are rounded up.
    public static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        if total < 60 { return "\(total) s" }
        let minutes = (total + 59) / 60
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
}

public struct Settings: Equatable {
    public var durationIndex = DurationScale.infiniteIndex
    public var displayMode = DisplayMode.keepOn
    public var wakeIndex = WakeIntervalScale.defaultIndex
    public var keepAliveEnabled = false
    public var keepAliveURL = ""
    public var keepAliveIndex = KeepAliveScale.defaultIndex

    public init() {}

    public static func load(from defaults: UserDefaults) -> Settings {
        var s = Settings()
        if let v = defaults.object(forKey: "durationIndex") as? Int { s.durationIndex = DurationScale.clamp(v) }
        if let v = defaults.object(forKey: "displayMode") as? Int, let mode = DisplayMode(rawValue: v) { s.displayMode = mode }
        if let v = defaults.object(forKey: "wakeIndex") as? Int { s.wakeIndex = WakeIntervalScale.clamp(v) }
        s.keepAliveEnabled = defaults.bool(forKey: "keepAliveEnabled")
        s.keepAliveURL = defaults.string(forKey: "keepAliveURL") ?? ""
        if let v = defaults.object(forKey: "keepAliveIndex") as? Int { s.keepAliveIndex = KeepAliveScale.clamp(v) }
        return s
    }

    public func save(to defaults: UserDefaults) {
        defaults.set(durationIndex, forKey: "durationIndex")
        defaults.set(displayMode.rawValue, forKey: "displayMode")
        defaults.set(wakeIndex, forKey: "wakeIndex")
        defaults.set(keepAliveEnabled, forKey: "keepAliveEnabled")
        defaults.set(keepAliveURL, forKey: "keepAliveURL")
        defaults.set(keepAliveIndex, forKey: "keepAliveIndex")
    }
}
