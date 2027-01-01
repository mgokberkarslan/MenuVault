import Foundation

/// Checks once a day for a new version of the `bw` tool and updates it with Homebrew on request.
/// Also reports a new version of MenuVault itself, which the user downloads from the release page.
@MainActor
final class UpdateStore: ObservableObject {
    enum State: Equatable {
        case idle, checking, updating
        case upToDate(String), available(String), updated(String), failed(String)
    }

    @Published private(set) var state = State.idle
    /// A newer MenuVault version that the user has not dismissed.
    @Published private(set) var newAppVersion: String?
    static let appPage = URL(string: "https://github.com/mgokberkarslan/MenuVault/releases/latest")!
    /// Called right before an update; the vault is locked here.
    var willUpdate: () -> Void = {}

    private let client: BWClient
    private let fetchLatest: () async throws -> String
    private let app: AppRelease?
    private let defaults: UserDefaults
    private var nextCheck = Date.distantPast

    /// The running MenuVault version and how to find the latest one.
    struct AppRelease {
        let version: String
        var fetchLatest: () async throws -> String = UpdateStore.latestFromGitHub
    }

    init(client: BWClient, fetchLatest: @escaping () async throws -> String = UpdateStore.latestFromHomebrew,
         app: AppRelease? = nil, defaults: UserDefaults = .standard) {
        self.client = client
        self.fetchLatest = fetchLatest
        self.app = app
        self.defaults = defaults
    }

    /// A `bw` installed another way is updated the way it was installed.
    var canUpdate: Bool { client.installedByHomebrew }
    var isBusy: Bool { state == .checking || state == .updating }

    /// Called by the timer. Silent: shows something only if there is a new version.
    func tick(now: Date = Date()) {
        guard now >= nextCheck, !isBusy else { return }
        nextCheck = now.addingTimeInterval(24 * 60 * 60)
        Task { await check(manual: false) }
    }

    func check(manual: Bool) async {
        guard !isBusy else { return }
        if manual { state = .checking }
        await checkApp(manual: manual)
        do {
            let latest = try await fetchLatest()
            let installed = try await client.version()
            guard state != .updating else { return }
            nextCheck = Date().addingTimeInterval(24 * 60 * 60)
            if Self.isNewer(latest, than: installed) {
                state = .available(latest)
            } else if manual {
                state = .upToDate(installed)
            } else if case .available = state {
                state = .idle
            }
        } catch {
            nextCheck = Date().addingTimeInterval(60 * 60)
            let offline = [.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost, .dnsLookupFailed, .timedOut].contains((error as? URLError)?.code)
            if manual { state = .failed(S.updateCheckFailed(offline ? S.offline : error.localizedDescription)) }
        }
    }

    /// Failures are silent; the next daily check tries again.
    private func checkApp(manual: Bool) async {
        guard let app, let latest = try? await app.fetchLatest() else { return }
        let dismissed = !manual && defaults.string(forKey: "dismissedAppVersion") == latest
        newAppVersion = Self.isNewer(latest, than: app.version) && !dismissed ? latest : nil
    }

    func dismissApp() {
        defaults.set(newAppVersion, forKey: "dismissedAppVersion")
        newAppVersion = nil
    }

    func update() async {
        guard case .available(let target) = state else { return }
        state = .updating
        willUpdate()
        do {
            try await client.upgradeCLI()
            let installed = try await client.version()
            state = Self.isNewer(target, than: installed)
                ? .failed(S.updateNotInstalled(target))
                : .updated(installed)
        } catch {
            state = .failed(S.updateFailed(error.localizedDescription))
        }
    }

    func dismiss() { if !isBusy { state = .idle } }

    static func isNewer(_ candidate: String, than installed: String) -> Bool {
        candidate.compare(installed, options: .numeric) == .orderedDescending
    }

    /// The latest published release; the request contains no account or vault information.
    nonisolated static func latestFromGitHub() async throws -> String {
        struct Release: Decodable { let tag_name: String }
        let url = URL(string: "https://api.github.com/repos/mgokberkarslan/MenuVault/releases/latest")!
        let request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let tag = try JSONDecoder().decode(Release.self, from: data).tag_name
        return tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
    }

    /// Homebrew's public version data; the request contains no account or vault information.
    nonisolated static func latestFromHomebrew() async throws -> String {
        struct Formula: Decodable {
            struct Versions: Decodable { let stable: String }
            let versions: Versions
        }
        let url = URL(string: "https://formulae.brew.sh/api/formula/bitwarden-cli.json")!
        let request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Formula.self, from: data).versions.stable
    }
}
