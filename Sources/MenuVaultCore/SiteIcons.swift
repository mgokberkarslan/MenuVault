import AppKit

/// Fetches website icons from the Bitwarden icon service. Only the domain name is sent.
/// The cache is in memory only, so that no trace of the user's accounts is left on disk.
@MainActor
final class SiteIcons {
    typealias Fetch = @Sendable (URL) async throws -> (Data, Int)

    private var base = URL(string: "https://icons.bitwarden.net")!
    private let fetch: Fetch
    private var loads: [String: Task<NSImage?, Never>] = [:]

    init(fetch: @escaping Fetch = { try await SiteIcons.download($0) }) { self.fetch = fetch }

    /// Picks the right service based on the server in the `bw status` output.
    func use(server: String?) {
        let next = Self.base(for: server)
        guard next != base else { return }
        base = next
        loads = [:]
    }

    static func base(for server: String?) -> URL {
        let fallback = URL(string: "https://icons.bitwarden.net")!
        guard let server, let url = URL(string: server), url.scheme == "https", let host = url.host()?.lowercased() else { return fallback }
        if host == "bitwarden.eu" || host.hasSuffix(".bitwarden.eu") { return URL(string: "https://icons.bitwarden.eu")! }
        if host == "bitwarden.com" || host.hasSuffix(".bitwarden.com") { return fallback }
        return url.appending(path: "icons")
    }

    func image(for host: String) async -> NSImage? {
        if let running = loads[host] { return await running.value }
        let url = base.appending(path: host).appending(path: "icon.png")
        let task = Task { [fetch] () -> NSImage? in
            guard let (data, status) = try? await fetch(url) else {
                // A connection error is not permanent; it is retried when the row appears again.
                self.loads[host] = nil
                return nil
            }
            guard status == 200, data.count < 1_000_000 else { return nil }
            return NSImage(data: data)
        }
        loads[host] = task
        return await task.value
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    nonisolated static func download(_ url: URL) async throws -> (Data, Int) {
        let (data, response) = try await session.data(from: url)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    /// The domain of the address; nil if it is not a web address or is on the local network.
    nonisolated static func host(from uri: String) -> String? {
        let text = uri.trimmingCharacters(in: .whitespaces)
        let full = text.contains("://") ? text : "https://" + text
        guard let url = URL(string: full), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host()?.lowercased(), host.contains("."), !host.contains(":"),
              let suffix = host.split(separator: ".").last, suffix.contains(where: \.isLetter),
              !["local", "localhost", "lan", "home", "internal", "arpa", "test", "onion"].contains(String(suffix)) else { return nil }
        return host
    }
}
