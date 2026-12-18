import Foundation

/// Maps the keep-alive slider to an interval.
public enum KeepAliveScale {
    public static let seconds = [10, 30, 60, 120, 300, 600, 900, 1800, 3600]
    public static let defaultIndex = 2

    public static func interval(at index: Int) -> TimeInterval {
        TimeInterval(seconds[clamp(index)])
    }

    public static func label(at index: Int) -> String {
        Format.duration(interval(at: index))
    }

    public static func clamp(_ index: Int) -> Int {
        min(max(index, 0), seconds.count - 1)
    }
}

/// What the user typed, as something that can be pinged and fetched.
public struct KeepAliveTarget: Equatable {
    public let url: URL
    public let host: String

    /// Accepts a full URL, or a bare host / address (fetched over http).
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let url = URL(string: trimmed.contains("://") ? trimmed : "http://" + trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty, !host.hasPrefix("-")
        else { return nil }
        self.url = url
        self.host = host
    }
}

public struct ProbeResult: Equatable {
    public var pingOK: Bool
    /// The HTTP status code, or `nil` when no reply came back.
    public var httpStatus: Int?

    public init(pingOK: Bool, httpStatus: Int?) {
        self.pingOK = pingOK
        self.httpStatus = httpStatus
    }

    public var summary: String {
        (pingOK ? "ping OK" : "no ping reply") + " · " + (httpStatus.map { "HTTP \($0)" } ?? "no HTTP reply")
    }
}

public protocol KeepAliveProber: AnyObject {
    /// `completion` is called on the main queue.
    func probe(_ target: KeepAliveTarget, completion: @escaping (ProbeResult) -> Void)
}

/// Sends one ICMP ping to the host and one HTTP GET to the URL.
public final class NetworkProber: KeepAliveProber {
    private let session: URLSession

    public init(timeout: TimeInterval = 10) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        session = URLSession(configuration: config)
    }

    public func probe(_ target: KeepAliveTarget, completion: @escaping (ProbeResult) -> Void) {
        let group = DispatchGroup()
        var pingOK = false
        var httpStatus: Int?

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            let ok = Self.ping(target.host)
            DispatchQueue.main.async { pingOK = ok; group.leave() }
        }

        group.enter()
        session.dataTask(with: target.url) { _, response, _ in
            let status = (response as? HTTPURLResponse)?.statusCode
            DispatchQueue.main.async { httpStatus = status; group.leave() }
        }.resume()

        group.notify(queue: .main) {
            completion(ProbeResult(pingOK: pingOK, httpStatus: httpStatus))
        }
    }

    private static func ping(_ host: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/sbin/ping")
        process.arguments = ["-c", "1", "-t", "5", host]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
