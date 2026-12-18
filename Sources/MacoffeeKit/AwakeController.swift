import Foundation

/// The on/off state, its time limit and the display behaviour.
/// `tick()` is expected about once a second while active.
public final class AwakeController {
    public private(set) var isActive = false
    /// When the session ends by itself; `nil` while off or with no time limit.
    public private(set) var endDate: Date?
    private var nextWake: Date?
    private var nextProbe: Date?
    private var probeInFlight = false
    private var lastProbe: (date: Date, result: ProbeResult)?

    public var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            if isActive {
                if settings.durationIndex != oldValue.durationIndex { scheduleEnd() }
                if settings.displayMode != oldValue.displayMode || settings.wakeIndex != oldValue.wakeIndex {
                    applyDisplay()
                }
                if settings.keepAliveURL != oldValue.keepAliveURL {
                    // Still being typed: wait for a pause before using it.
                    lastProbe = nil
                    nextProbe = keepAliveTarget == nil ? nil : now().addingTimeInterval(2)
                } else if settings.keepAliveEnabled != oldValue.keepAliveEnabled
                            || settings.keepAliveIndex != oldValue.keepAliveIndex {
                    applyKeepAlive()
                }
            }
            onSettingsChange?(settings)
            onChange?()
        }
    }

    /// Called whenever something a UI would show has changed.
    public var onChange: (() -> Void)?
    public var onSettingsChange: ((Settings) -> Void)?

    private let backend: PowerBackend
    private let prober: KeepAliveProber?
    private let now: () -> Date

    public init(settings: Settings = Settings(), backend: PowerBackend, prober: KeepAliveProber? = nil,
                now: @escaping () -> Date = Date.init) {
        self.settings = settings
        self.backend = backend
        self.prober = prober
        self.now = now
    }

    public func start() {
        guard !isActive else { return }
        isActive = true
        scheduleEnd()
        backend.setSystemAwake(true)
        applyDisplay()
        applyKeepAlive()
        onChange?()
    }

    public func stop() {
        guard isActive else { return }
        isActive = false
        endDate = nil
        nextWake = nil
        nextProbe = nil
        lastProbe = nil
        backend.setSystemAwake(false)
        backend.setDisplayAwake(false)
        onChange?()
    }

    public func toggle() {
        if isActive { stop() } else { start() }
    }

    public func tick() {
        guard isActive else { return }
        let t = now()
        if let end = endDate, t >= end {
            stop()
            return
        }
        if let wake = nextWake, t >= wake {
            backend.pulseDisplay()
            nextWake = t.addingTimeInterval(WakeIntervalScale.interval(at: settings.wakeIndex))
        }
        if let probe = nextProbe, t >= probe { runProbe() }
        onChange?()
    }

    public var remaining: TimeInterval? {
        endDate.map { max(0, $0.timeIntervalSince(now())) }
    }

    public var statusText: String {
        guard isActive else { return "Off — normal sleep settings" }
        guard let remaining else { return "On until you turn it off" }
        return "On — \(Format.duration(remaining)) left"
    }

    /// One line about the VPN keep-alive, for the UI.
    public var keepAliveStatus: String {
        guard settings.keepAliveEnabled else { return "Pings the host and fetches the URL" }
        guard keepAliveTarget != nil else { return "Enter a URL or host inside the VPN" }
        guard isActive else { return "Runs while Keep Mac Awake is on" }
        guard let lastProbe else { return "Checking…" }
        return "\(Self.timeFormatter.string(from: lastProbe.date)) — \(lastProbe.result.summary)"
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()

    private var keepAliveTarget: KeepAliveTarget? {
        settings.keepAliveEnabled ? KeepAliveTarget(settings.keepAliveURL) : nil
    }

    private func applyKeepAlive() {
        lastProbe = nil
        nextProbe = nil
        if keepAliveTarget != nil { runProbe() }
    }

    private func runProbe() {
        guard let target = keepAliveTarget else {
            nextProbe = nil
            return
        }
        nextProbe = now().addingTimeInterval(KeepAliveScale.interval(at: settings.keepAliveIndex))
        guard let prober, !probeInFlight else { return }
        probeInFlight = true
        prober.probe(target) { [weak self] result in
            guard let self else { return }
            self.probeInFlight = false
            guard self.isActive, self.keepAliveTarget == target else { return }
            self.lastProbe = (self.now(), result)
            self.onChange?()
        }
    }

    private func scheduleEnd() {
        endDate = DurationScale.duration(at: settings.durationIndex).map { now().addingTimeInterval($0) }
    }

    private func applyDisplay() {
        backend.setDisplayAwake(settings.displayMode == .keepOn)
        nextWake = settings.displayMode == .wakePeriodically
            ? now().addingTimeInterval(WakeIntervalScale.interval(at: settings.wakeIndex))
            : nil
    }
}
