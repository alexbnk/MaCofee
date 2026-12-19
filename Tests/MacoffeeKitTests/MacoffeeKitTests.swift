import AppKit
import XCTest
@testable import MacoffeeKit

final class FakeBackend: PowerBackend {
    var systemAwake = false
    var displayAwake = false
    var pulses = 0
    func setSystemAwake(_ on: Bool) { systemAwake = on }
    func setDisplayAwake(_ on: Bool) { displayAwake = on }
    func pulseDisplay() { pulses += 1 }
}

final class FakeProber: KeepAliveProber {
    var targets: [KeepAliveTarget] = []
    var result = ProbeResult(pingOK: true, httpStatus: 200)
    func probe(_ target: KeepAliveTarget, completion: @escaping (ProbeResult) -> Void) {
        targets.append(target)
        completion(result)
    }
}

final class ScaleTests: XCTestCase {
    func testDurationScale() {
        XCTAssertEqual(DurationScale.duration(at: 0), 15 * 60)
        XCTAssertEqual(DurationScale.duration(at: 3), 60 * 60)
        XCTAssertEqual(DurationScale.duration(at: DurationScale.infiniteIndex - 1), 24 * 3600)
        XCTAssertNil(DurationScale.duration(at: DurationScale.infiniteIndex))
        XCTAssertNil(DurationScale.duration(at: 999))
        XCTAssertEqual(DurationScale.duration(at: -5), 15 * 60)
        XCTAssertEqual(DurationScale.label(at: 9), "2 h 30 min")
        XCTAssertEqual(DurationScale.label(at: DurationScale.infiniteIndex), "Until turned off")
    }

    func testFormat() {
        XCTAssertEqual(Format.duration(42), "42 s")
        XCTAssertEqual(Format.duration(60), "1 min")
        XCTAssertEqual(Format.duration(61), "2 min")
        XCTAssertEqual(Format.duration(7200), "2 h")
        XCTAssertEqual(Format.duration(86400), "24 h")
    }

    func testSettingsRoundTrip() {
        let name = "macoffee-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }

        XCTAssertEqual(Settings.load(from: defaults), Settings())
        var s = Settings()
        s.durationIndex = 7
        s.displayMode = .wakePeriodically
        s.wakeIndex = 5
        s.keepAliveEnabled = true
        s.keepAliveURL = "https://intranet.example/health"
        s.keepAliveIndex = 4
        s.save(to: defaults)
        XCTAssertEqual(Settings.load(from: defaults), s)

        defaults.set(5000, forKey: "durationIndex")
        defaults.set(42, forKey: "displayMode")
        let loaded = Settings.load(from: defaults)
        XCTAssertEqual(loaded.durationIndex, DurationScale.infiniteIndex)
        XCTAssertEqual(loaded.displayMode, .keepOn)
    }
}

final class AwakeControllerTests: XCTestCase {
    var clock = Date(timeIntervalSince1970: 1_000_000)
    var backend = FakeBackend()
    var prober = FakeProber()

    func make(_ configure: (inout Settings) -> Void = { _ in }) -> AwakeController {
        var settings = Settings()
        configure(&settings)
        return AwakeController(settings: settings, backend: backend, prober: prober, now: { self.clock })
    }

    func testInfiniteSessionKeepsSystemAndDisplayAwakeUntilStopped() {
        let c = make()
        c.start()
        XCTAssertTrue(backend.systemAwake)
        XCTAssertTrue(backend.displayAwake)
        clock += 30 * 24 * 3600
        c.tick()
        XCTAssertTrue(c.isActive)
        XCTAssertNil(c.remaining)

        c.stop()
        XCTAssertFalse(backend.systemAwake)
        XCTAssertFalse(backend.displayAwake)
    }

    func testTimedSessionEndsByItself() {
        let c = make { $0.durationIndex = 0 } // 15 min
        c.start()
        clock += 14 * 60
        c.tick()
        XCTAssertTrue(c.isActive)
        XCTAssertEqual(c.remaining, 60)
        XCTAssertEqual(c.statusText, "On — 1 min left")

        clock += 60
        c.tick()
        XCTAssertFalse(c.isActive)
        XCTAssertFalse(backend.systemAwake)
        XCTAssertFalse(backend.displayAwake)
    }

    func testAllowSleepLeavesDisplayAlone() {
        let c = make { $0.displayMode = .allowSleep }
        c.start()
        XCTAssertTrue(backend.systemAwake)
        XCTAssertFalse(backend.displayAwake)
        clock += 3600
        c.tick()
        XCTAssertEqual(backend.pulses, 0)
    }

    func testPeriodicWakePulsesOncePerInterval() {
        let c = make { $0.displayMode = .wakePeriodically; $0.wakeIndex = 2 } // 5 min
        c.start()
        XCTAssertFalse(backend.displayAwake)
        for _ in 0..<(16 * 60) { // 16 minutes of one-second ticks
            clock += 1
            c.tick()
        }
        XCTAssertEqual(backend.pulses, 3)
    }

    func testChangingSettingsWhileActiveAppliesImmediately() {
        let c = make()
        c.start()
        c.settings.displayMode = .allowSleep
        XCTAssertFalse(backend.displayAwake)
        XCTAssertTrue(backend.systemAwake)

        c.settings.durationIndex = 3 // 1 h from now
        XCTAssertEqual(c.remaining, 3600)
        c.settings.displayMode = .keepOn
        XCTAssertTrue(backend.displayAwake)
    }

    func testKeepAliveTargetParsing() {
        XCTAssertEqual(KeepAliveTarget("10.0.0.1")?.url.absoluteString, "http://10.0.0.1")
        XCTAssertEqual(KeepAliveTarget(" https://intranet.example/health ")?.host, "intranet.example")
        XCTAssertNil(KeepAliveTarget(""))
        XCTAssertNil(KeepAliveTarget("ftp://host/file"))
        XCTAssertNil(KeepAliveTarget("-c 100 host"))
    }

    func testKeepAliveProbesAtOnceThenOncePerInterval() {
        let c = make { $0.keepAliveEnabled = true; $0.keepAliveURL = "10.0.0.1"; $0.keepAliveIndex = 2 } // 1 min
        XCTAssertEqual(c.keepAliveStatus, "Runs while Keep Mac Awake is on")
        c.start()
        XCTAssertEqual(prober.targets.count, 1)
        XCTAssertTrue(c.keepAliveStatus.hasSuffix("ping OK · HTTP 200"))
        for _ in 0..<150 {
            clock += 1
            c.tick()
        }
        XCTAssertEqual(prober.targets.count, 3)

        c.stop()
        clock += 600
        c.tick()
        XCTAssertEqual(prober.targets.count, 3)
    }

    func testKeepAliveOffOrWithoutTargetNeverProbes() {
        let c = make { $0.keepAliveURL = "10.0.0.1" }
        c.start()
        clock += 3600
        c.tick()
        XCTAssertTrue(prober.targets.isEmpty)

        c.settings.keepAliveURL = ""
        c.settings.keepAliveEnabled = true
        c.tick()
        XCTAssertTrue(prober.targets.isEmpty)
        XCTAssertEqual(c.keepAliveStatus, "Enter a URL or host inside the VPN")
    }

    func testTypingAUrlWaitsForAPauseBeforeProbing() {
        let c = make { $0.keepAliveEnabled = true }
        c.start()
        for text in ["1", "10", "10.0", "10.0.0.1"] {
            c.settings.keepAliveURL = text
            clock += 0.5
            c.tick()
        }
        XCTAssertTrue(prober.targets.isEmpty)
        clock += 2
        c.tick()
        XCTAssertEqual(prober.targets.map(\.host), ["10.0.0.1"])
    }

    func testFailedProbeIsReported() {
        prober.result = ProbeResult(pingOK: false, httpStatus: nil)
        let c = make { $0.keepAliveEnabled = true; $0.keepAliveURL = "10.0.0.1" }
        c.start()
        XCTAssertTrue(c.keepAliveStatus.hasSuffix("no ping reply · no HTTP reply"))
    }

    func testCallbacks() {
        let c = make()
        var changes = 0
        var saved: Settings?
        c.onChange = { changes += 1 }
        c.onSettingsChange = { saved = $0 }
        c.toggle()
        c.toggle()
        XCTAssertEqual(changes, 2)
        c.settings.wakeIndex = 1
        XCTAssertEqual(saved?.wakeIndex, 1)
    }
}

/// Uses the real ping and URLSession against this Mac itself.
final class NetworkProberTests: XCTestCase {
    func testLoopbackAnswersPingAndRefusesHTTP() throws {
        let done = expectation(description: "probe")
        var result: ProbeResult?
        // Port 9 (discard) is closed, so the GET fails fast while the ping succeeds.
        NetworkProber(timeout: 3).probe(try XCTUnwrap(KeepAliveTarget("http://127.0.0.1:9/"))) {
            result = $0
            done.fulfill()
        }
        wait(for: [done], timeout: 15)
        XCTAssertEqual(result, ProbeResult(pingOK: true, httpStatus: nil))
    }
}

/// Talks to the real power management system.
final class IOKitPowerBackendTests: XCTestCase {
    func assertions() throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "assertions"]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        // Only this process's lines: an installed Macoffee may be running and switched on.
        let own = "pid \(ProcessInfo.processInfo.processIdentifier)("
        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n").filter { $0.contains(own) }.joined(separator: "\n")
    }

    func testAssertionsAppearAndDisappear() throws {
        let backend = IOKitPowerBackend()
        backend.setSystemAwake(true)
        backend.setDisplayAwake(true)
        var out = try assertions()
        XCTAssertTrue(out.contains("PreventUserIdleSystemSleep named: \"\(IOKitPowerBackend.systemReason)\""))
        XCTAssertTrue(out.contains("PreventSystemSleep named: \"\(IOKitPowerBackend.systemReason)\""))
        XCTAssertTrue(out.contains("PreventUserIdleDisplaySleep named: \"\(IOKitPowerBackend.displayReason)\""))

        backend.setDisplayAwake(false)
        out = try assertions()
        XCTAssertFalse(out.contains(IOKitPowerBackend.displayReason))
        XCTAssertTrue(out.contains(IOKitPowerBackend.systemReason))

        backend.pulseDisplay()
        XCTAssertTrue(try assertions().contains(IOKitPowerBackend.pulseReason))

        backend.setSystemAwake(false)
        backend.setDisplayAwake(false)
        XCTAssertFalse(try assertions().contains("Macoffee"))
    }
}

final class PanelViewTests: XCTestCase {
    func testPanelLaysOutAndFollowsTheController() throws {
        let controller = AwakeController(settings: Settings(), backend: FakeBackend(), prober: FakeProber())
        let panel = PanelView(controller: controller)
        XCTAssertEqual(panel.frame.width, 300)
        XCTAssertGreaterThan(panel.frame.height, 250)

        controller.settings.durationIndex = 9
        controller.settings.displayMode = .wakePeriodically
        controller.settings.keepAliveEnabled = true
        controller.settings.keepAliveURL = "https://intranet.example/health"
        controller.start()
        panel.refresh()

        // Set MACOFFEE_SNAPSHOT=/some/file.png to look at the result.
        if let path = ProcessInfo.processInfo.environment["MACOFFEE_SNAPSHOT"] {
            panel.appearance = NSAppearance(named: .aqua)
            panel.layoutSubtreeIfNeeded()
            // Rendered at 2x on white, for the README and web site.
            let size = panel.bounds.size
            let rep = try XCTUnwrap(NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            rep.size = size
            let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: rep))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            NSColor.white.setFill()
            panel.bounds.fill()
            NSGraphicsContext.restoreGraphicsState()
            panel.cacheDisplay(in: panel.bounds, to: rep)
            try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path))
        }
    }
}
